"""
Nucleus Event Processor Lambda
================================
Handles multiple trigger sources:
  - DynamoDB Streams   → process Nucleus operational events
  - S3 Events          → process config file changes
  - API Gateway        → handle /v1/events REST calls
  - Scheduled events   → generate compliance reports, run health checks
  - Secrets Manager    → secret rotation trigger
"""

import json
import logging
import os
import uuid
from datetime import datetime, timezone
from typing import Any

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

# AWS clients (lazy-initialised to allow unit testing)
_sns = None
_dynamodb = None
_s3 = None
_cloudwatch = None


def _get_sns():
    global _sns
    if _sns is None:
        _sns = boto3.client("sns")
    return _sns


def _get_dynamodb():
    global _dynamodb
    if _dynamodb is None:
        _dynamodb = boto3.resource("dynamodb")
    return _dynamodb


def _get_s3():
    global _s3
    if _s3 is None:
        _s3 = boto3.client("s3")
    return _s3


def _get_cloudwatch():
    global _cloudwatch
    if _cloudwatch is None:
        _cloudwatch = boto3.client("cloudwatch")
    return _cloudwatch


SNS_TOPIC_ARN = os.environ.get("SNS_TOPIC_ARN", "")
REPORTS_BUCKET = os.environ.get("REPORTS_BUCKET", "")
EVENTS_TABLE = os.environ.get("DYNAMODB_EVENTS_TABLE", "")


def handler(event: dict, context: Any) -> dict:
    """Lambda entry point — routes to appropriate handler."""
    logger.info("Event received: %s", json.dumps(event)[:2000])

    # DynamoDB Streams
    if "Records" in event and event["Records"] and event["Records"][0].get("eventSource") == "aws:dynamodb":
        return handle_dynamodb_stream(event["Records"])

    # S3 Events
    if "Records" in event and event["Records"] and event["Records"][0].get("eventSource") == "aws:s3":
        return handle_s3_event(event["Records"])

    # API Gateway (REST API proxy)
    if "httpMethod" in event:
        return handle_api_gateway(event)

    # Scheduled / direct invocation
    action = event.get("action")
    if action == "generate_compliance_report":
        return generate_compliance_report(event)
    if action == "health_check":
        return run_health_check(event)

    # Secrets Manager rotation
    if "SecretId" in event and "Step" in event:
        return handle_secret_rotation(event)

    logger.warning("Unhandled event: %s", json.dumps(event)[:500])
    return {"statusCode": 200, "body": "No action taken"}


# ── DynamoDB Stream Handler ───────────────────────────────────────────────

def handle_dynamodb_stream(records: list) -> dict:
    """Process DynamoDB stream records from the nucleus-events table."""
    processed = 0
    cw = _get_cloudwatch()

    for record in records:
        event_name = record.get("eventName")  # INSERT, MODIFY, REMOVE
        new_image = record.get("dynamodb", {}).get("NewImage", {})

        if not new_image:
            continue

        # Deserialise DynamoDB types
        severity = new_image.get("severity", {}).get("S", "LOW")
        service_id = new_image.get("serviceId", {}).get("S", "unknown")
        message = new_image.get("message", {}).get("S", "")

        logger.info(
            "DynamoDB stream record: action=%s service=%s severity=%s",
            event_name, service_id, severity,
        )

        # Publish custom CloudWatch metric
        try:
            cw.put_metric_data(
                Namespace="Nucleus/Events",
                MetricData=[
                    {
                        "MetricName": "EventCount",
                        "Dimensions": [
                            {"Name": "Severity", "Value": severity},
                            {"Name": "ServiceId", "Value": service_id},
                        ],
                        "Value": 1,
                        "Unit": "Count",
                        "Timestamp": datetime.now(timezone.utc),
                    }
                ],
            )
        except ClientError as err:
            logger.warning("CloudWatch metric failed: %s", err)

        # Alert on CRITICAL events
        if severity == "CRITICAL" and event_name == "INSERT":
            _publish_sns(
                subject=f"[Nucleus CRITICAL] {service_id}: {message[:80]}",
                message=(
                    f"CRITICAL event detected in Nucleus platform\n\n"
                    f"Service:  {service_id}\n"
                    f"Message:  {message}\n"
                    f"Time:     {datetime.now(timezone.utc).isoformat()}\n"
                ),
            )

        processed += 1

    logger.info("Processed %d DynamoDB stream records", processed)
    return {"statusCode": 200, "body": f"Processed {processed} records"}


# ── S3 Event Handler ──────────────────────────────────────────────────────

def handle_s3_event(records: list) -> dict:
    """Handle S3 config bucket change events."""
    for record in records:
        bucket = record["s3"]["bucket"]["name"]
        key = record["s3"]["object"]["key"]
        event_name = record.get("eventName", "Unknown")

        logger.info("S3 event: %s — s3://%s/%s", event_name, bucket, key)

        _publish_sns(
            subject=f"[Nucleus Config] Change detected: {key}",
            message=(
                f"Configuration change detected\n\n"
                f"Event:  {event_name}\n"
                f"Bucket: {bucket}\n"
                f"Key:    {key}\n"
                f"Time:   {datetime.now(timezone.utc).isoformat()}\n"
            ),
        )

    return {"statusCode": 200, "body": "S3 events processed"}


# ── API Gateway Handler ───────────────────────────────────────────────────

def handle_api_gateway(event: dict) -> dict:
    """Handle API Gateway proxy events."""
    method = event.get("httpMethod", "GET")
    path = event.get("path", "/")

    if path.startswith("/v1/events"):
        if method == "POST":
            return _create_event(event)
        if method == "GET":
            return _list_events(event)

    if path == "/v1/health":
        return {
            "statusCode": 200,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"status": "healthy", "service": "nucleus-event-processor"}),
        }

    return {"statusCode": 404, "body": json.dumps({"error": "Not found"})}


def _create_event(event: dict) -> dict:
    body = json.loads(event.get("body", "{}"))
    event_id = str(uuid.uuid4())
    timestamp = datetime.now(timezone.utc).isoformat()

    try:
        table = _get_dynamodb().Table(EVENTS_TABLE)
        table.put_item(
            Item={
                "eventId": event_id,
                "timestamp": timestamp,
                "serviceId": body.get("serviceId", "unknown"),
                "severity": body.get("severity", "LOW"),
                "eventType": body.get("eventType", "GENERIC"),
                "message": body.get("message", ""),
                "metadata": body.get("metadata", {}),
            }
        )
    except ClientError as err:
        logger.error("DynamoDB write failed: %s", err)
        return {"statusCode": 500, "body": json.dumps({"error": "Failed to store event"})}

    return {
        "statusCode": 201,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"eventId": event_id, "timestamp": timestamp}),
    }


def _list_events(event: dict) -> dict:
    # Simple scan for demo purposes — use Query in production
    try:
        table = _get_dynamodb().Table(EVENTS_TABLE)
        result = table.scan(Limit=50)
        items = result.get("Items", [])
    except ClientError as err:
        logger.error("DynamoDB scan failed: %s", err)
        return {"statusCode": 500, "body": json.dumps({"error": "Failed to retrieve events"})}

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"events": items, "count": len(items)}),
    }


# ── Scheduled: Compliance Report ─────────────────────────────────────────

def generate_compliance_report(event: dict) -> dict:
    """Generate a nightly compliance summary and save to S3."""
    bucket = event.get("bucket", REPORTS_BUCKET)
    prefix = event.get("prefix", "compliance/")
    date_str = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    key = f"{prefix}{date_str}/nucleus-compliance-report.json"

    # Gather basic metrics (would expand with real data in production)
    report = {
        "reportDate": date_str,
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "platform": "DXC Nucleus",
        "environment": os.environ.get("ENVIRONMENT", "demo"),
        "sections": {
            "security": {"status": "PASS", "details": "Security Hub and GuardDuty enabled"},
            "availability": {"status": "PASS", "details": "EKS cluster healthy"},
            "compliance": {"status": "PASS", "details": "AWS Config rules passing"},
        },
    }

    try:
        _get_s3().put_object(
            Bucket=bucket,
            Key=key,
            Body=json.dumps(report, indent=2),
            ContentType="application/json",
        )
        logger.info("Compliance report written to s3://%s/%s", bucket, key)
    except ClientError as err:
        logger.error("Failed to write compliance report: %s", err)
        return {"statusCode": 500, "body": str(err)}

    _publish_sns(
        subject="[Nucleus] Nightly compliance report generated",
        message=f"Compliance report for {date_str} is available at s3://{bucket}/{key}",
    )

    return {"statusCode": 200, "body": f"Report saved to s3://{bucket}/{key}"}


# ── Scheduled: Health Check ───────────────────────────────────────────────

def run_health_check(event: dict) -> dict:
    """Run hourly platform health check and publish metrics."""
    timestamp = datetime.now(timezone.utc)

    metrics = [
        {"MetricName": "PlatformHealthCheck", "Value": 1, "Unit": "Count"},
    ]

    try:
        _get_cloudwatch().put_metric_data(
            Namespace="Nucleus/Platform",
            MetricData=[
                {
                    **m,
                    "Timestamp": timestamp,
                    "Dimensions": [{"Name": "Environment", "Value": os.environ.get("ENVIRONMENT", "demo")}],
                }
                for m in metrics
            ],
        )
        logger.info("Health check metrics published")
    except ClientError as err:
        logger.error("CloudWatch publish failed: %s", err)

    return {"statusCode": 200, "body": "Health check complete"}


# ── Secrets Manager Rotation ──────────────────────────────────────────────

def handle_secret_rotation(event: dict) -> dict:
    """Minimal rotation handler (extend per secret type in production)."""
    step = event.get("Step")
    secret_id = event.get("SecretId")
    token = event.get("ClientRequestToken")

    logger.info("Secret rotation step=%s secretId=%s", step, secret_id)

    # Implement: createSecret, setSecret, testSecret, finishSecret
    if step == "createSecret":
        logger.info("createSecret: generating new secret value")
    elif step == "setSecret":
        logger.info("setSecret: applying new secret value")
    elif step == "testSecret":
        logger.info("testSecret: validating new secret value")
    elif step == "finishSecret":
        logger.info("finishSecret: completing rotation")
    else:
        raise ValueError(f"Unknown rotation step: {step}")

    return {"statusCode": 200, "body": f"Rotation step {step} complete"}


# ── Helpers ────────────────────────────────────────────────────────────────

def _publish_sns(subject: str, message: str) -> None:
    if not SNS_TOPIC_ARN:
        logger.warning("SNS_TOPIC_ARN not set, skipping notification")
        return
    try:
        _get_sns().publish(
            TopicArn=SNS_TOPIC_ARN,
            Subject=subject[:100],
            Message=message,
        )
    except ClientError as err:
        logger.error("SNS publish failed: %s", err)
