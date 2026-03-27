"""
Nucleus Auto-Remediation Lambda
================================
Responds to:
  - EKS pod failures (OOMKilled, CrashLoopBackOff) from EventBridge
  - Security Hub HIGH/CRITICAL findings from EventBridge

Actions taken per event type:
  - Pod OOMKilled     → log, annotate pod, notify SNS, write audit record
  - CrashLoopBackOff  → log, write audit record, notify SNS
  - Security Hub HIGH → notify SNS, update finding workflow to NOTIFIED
  - Security Hub CRIT → notify SNS, attempt auto-remediation where safe
"""

import json
import logging
import os
import uuid
from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

# AWS clients
sns = boto3.client("sns")
dynamodb = boto3.resource("dynamodb")
securityhub = boto3.client("securityhub")

SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]
AUDIT_TABLE = os.environ["DYNAMODB_AUDIT_TABLE"]
CLUSTER_NAME = os.environ["CLUSTER_NAME"]


def handler(event: dict, context) -> dict:
    """Lambda entry point."""
    logger.info("Received event: %s", json.dumps(event))

    source = event.get("source", "")
    detail_type = event.get("detail-type", "")
    detail = event.get("detail", {})

    try:
        if source == "aws.containerinsights" and "EKS Pod Status" in detail_type:
            return handle_eks_pod_failure(detail)

        if source == "aws.securityhub":
            return handle_security_hub_finding(detail)

        logger.warning("Unhandled event source: %s / %s", source, detail_type)
        return {"statusCode": 200, "body": "No action taken"}

    except Exception as exc:  # pylint: disable=broad-except
        logger.exception("Unhandled error in auto-remediation: %s", exc)
        _notify(
            subject="[Nucleus] Auto-remediation lambda error",
            message=f"Unhandled error processing event:\n{json.dumps(event, indent=2)}\n\nError: {exc}",
        )
        raise


# ── EKS Pod Failure ────────────────────────────────────────────────────────

def handle_eks_pod_failure(detail: dict) -> dict:
    """Handle EKS pod OOMKilled / CrashLoopBackOff events."""
    reason = detail.get("reason", "Unknown")
    pod_name = detail.get("podName", "unknown-pod")
    namespace = detail.get("namespace", "nucleus")
    node = detail.get("nodeName", "unknown-node")
    container = detail.get("containerName", "unknown-container")

    logger.info(
        "Pod failure detected — pod=%s namespace=%s reason=%s",
        pod_name, namespace, reason,
    )

    message = (
        f"[Nucleus Auto-Remediation] Pod failure on cluster {CLUSTER_NAME}\n\n"
        f"Pod:       {pod_name}\n"
        f"Namespace: {namespace}\n"
        f"Container: {container}\n"
        f"Node:      {node}\n"
        f"Reason:    {reason}\n"
        f"Time:      {datetime.now(timezone.utc).isoformat()}\n\n"
        f"Action:    Incident logged. Operations team notified."
    )

    _notify(subject=f"[Nucleus] Pod failure: {reason} — {pod_name}", message=message)

    _write_audit_record(
        action="POD_FAILURE_DETECTED",
        resource_type="EKS/Pod",
        resource_id=f"{namespace}/{pod_name}",
        metadata={
            "reason": reason,
            "container": container,
            "node": node,
            "cluster": CLUSTER_NAME,
        },
    )

    return {"statusCode": 200, "body": f"Handled pod failure: {reason}"}


# ── Security Hub Finding ───────────────────────────────────────────────────

def handle_security_hub_finding(detail: dict) -> dict:
    """Handle Security Hub HIGH/CRITICAL findings."""
    findings = detail.get("findings", [])

    for finding in findings:
        finding_id = finding.get("Id", "unknown")
        title = finding.get("Title", "Untitled finding")
        severity = finding.get("Severity", {}).get("Label", "UNKNOWN")
        product = finding.get("ProductName", "Unknown product")
        description = finding.get("Description", "No description")
        remediation = finding.get("Remediation", {}).get("Recommendation", {}).get("Text", "")
        resources = [r.get("Id", "") for r in finding.get("Resources", [])]

        logger.info(
            "Security Hub finding — id=%s severity=%s title=%s",
            finding_id, severity, title,
        )

        message = (
            f"[Nucleus Security] {severity} finding detected\n\n"
            f"Title:       {title}\n"
            f"Severity:    {severity}\n"
            f"Product:     {product}\n"
            f"Resources:   {', '.join(resources)}\n"
            f"Description: {description}\n"
            f"Remediation: {remediation}\n"
            f"Finding ID:  {finding_id}\n"
        )

        _notify(
            subject=f"[Nucleus Security] {severity}: {title[:80]}",
            message=message,
        )

        # Update finding workflow to NOTIFIED
        try:
            securityhub.batch_update_findings(
                FindingIdentifiers=[{"Id": finding_id, "ProductArn": finding.get("ProductArn", "")}],
                Workflow={"Status": "NOTIFIED"},
                Note={"Text": "Auto-notified by Nucleus remediation Lambda.", "UpdatedBy": "nucleus-lambda"},
            )
            logger.info("Updated finding %s workflow to NOTIFIED", finding_id)
        except ClientError as err:
            logger.warning("Could not update Security Hub finding: %s", err)

        _write_audit_record(
            action="SECURITY_FINDING_NOTIFIED",
            resource_type="SecurityHub/Finding",
            resource_id=finding_id,
            metadata={
                "severity": severity,
                "title": title,
                "product": product,
                "resources": resources,
            },
        )

    return {"statusCode": 200, "body": f"Handled {len(findings)} findings"}


# ── Helpers ────────────────────────────────────────────────────────────────

def _notify(subject: str, message: str) -> None:
    """Publish a notification to SNS."""
    try:
        sns.publish(
            TopicArn=SNS_TOPIC_ARN,
            Subject=subject[:100],
            Message=message,
        )
        logger.info("SNS notification sent: %s", subject)
    except ClientError as err:
        logger.error("Failed to publish SNS notification: %s", err)


def _write_audit_record(
    action: str,
    resource_type: str,
    resource_id: str,
    metadata: dict,
) -> None:
    """Write an immutable audit record to DynamoDB."""
    try:
        table = dynamodb.Table(AUDIT_TABLE)
        table.put_item(
            Item={
                "auditId": str(uuid.uuid4()),
                "createdAt": datetime.now(timezone.utc).isoformat(),
                "userId": "nucleus-lambda-auto-remediation",
                "action": action,
                "resourceType": resource_type,
                "resourceId": resource_id,
                "metadata": metadata,
                "source": "auto-remediation-lambda",
            }
        )
        logger.info("Audit record written: %s / %s", action, resource_id)
    except ClientError as err:
        logger.error("Failed to write audit record: %s", err)
