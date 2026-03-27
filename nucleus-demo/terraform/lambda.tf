# ─────────────────────────────────────────────────────────────────────────────
# Lambda — Nucleus Automation Functions
#
# Functions:
#   auto-remediation  → respond to EKS failures and Security Hub findings
#   event-processor   → process DynamoDB streams, S3 events, scheduled jobs
# ─────────────────────────────────────────────────────────────────────────────

data "archive_file" "auto_remediation" {
  type        = "zip"
  source_dir  = "${path.root}/../lambda/auto-remediation"
  output_path = "${path.root}/../lambda/auto-remediation.zip"
}

data "archive_file" "event_processor" {
  type        = "zip"
  source_dir  = "${path.root}/../lambda/event-processor"
  output_path = "${path.root}/../lambda/event-processor.zip"
}

resource "aws_lambda_function" "auto_remediation" {
  function_name    = "${local.name_prefix}-auto-remediation"
  description      = "Nucleus automated remediation for EKS and security findings"
  filename         = data.archive_file.auto_remediation.output_path
  source_code_hash = data.archive_file.auto_remediation.output_base64sha256
  handler          = "index.handler"
  runtime          = "python3.12"
  role             = aws_iam_role.lambda_auto_remediation.arn
  timeout          = 60
  memory_size      = 256

  environment {
    variables = {
      CLUSTER_NAME        = var.cluster_name
      AWS_ACCOUNT_ID_VAR  = data.aws_caller_identity.current.account_id
      SNS_TOPIC_ARN       = aws_sns_topic.nucleus_notifications.arn
      DYNAMODB_AUDIT_TABLE = aws_dynamodb_table.nucleus_audit.name
      LOG_LEVEL           = "INFO"
    }
  }

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.eks_nodes.id]
  }

  tracing_config {
    mode = "Active" # X-Ray tracing
  }

  layers = [aws_lambda_layer_version.nucleus_utils.arn]

  tags = { Name = "${local.name_prefix}-auto-remediation" }
}

resource "aws_lambda_function" "event_processor" {
  function_name    = "${local.name_prefix}-event-processor"
  description      = "Nucleus event processor for DynamoDB streams and scheduled jobs"
  filename         = data.archive_file.event_processor.output_path
  source_code_hash = data.archive_file.event_processor.output_base64sha256
  handler          = "index.handler"
  runtime          = "python3.12"
  role             = aws_iam_role.lambda_event_processor.arn
  timeout          = 300
  memory_size      = 512

  environment {
    variables = {
      CLUSTER_NAME          = var.cluster_name
      SNS_TOPIC_ARN         = aws_sns_topic.nucleus_notifications.arn
      REPORTS_BUCKET        = aws_s3_bucket.nucleus["reports"].bucket
      DYNAMODB_EVENTS_TABLE = aws_dynamodb_table.nucleus_events.name
      AURORA_ENDPOINT       = aws_rds_cluster.nucleus.endpoint
      LOG_LEVEL             = "INFO"
    }
  }

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.eks_nodes.id]
  }

  tracing_config {
    mode = "Active"
  }

  layers = [aws_lambda_layer_version.nucleus_utils.arn]

  tags = { Name = "${local.name_prefix}-event-processor" }
}

# ── DynamoDB Stream Trigger ───────────────────────────────────────────────────

resource "aws_lambda_event_source_mapping" "dynamodb_events_stream" {
  event_source_arn              = aws_dynamodb_table.nucleus_events.stream_arn
  function_name                 = aws_lambda_function.event_processor.arn
  starting_position             = "LATEST"
  batch_size                    = 100
  maximum_batching_window_in_seconds = 5
  bisect_batch_on_function_error = true

  destination_config {
    on_failure {
      destination_arn = aws_sqs_queue.lambda_dlq.arn
    }
  }
}

# ── S3 permission for event-processor ────────────────────────────────────────

resource "aws_lambda_permission" "s3_event_processor" {
  statement_id  = "AllowS3ConfigBucket"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.event_processor.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.nucleus["config"].arn
}

# ── Dead Letter Queue ─────────────────────────────────────────────────────────

resource "aws_sqs_queue" "lambda_dlq" {
  name                      = "${local.name_prefix}-lambda-dlq"
  message_retention_seconds = 1209600 # 14 days
  kms_master_key_id         = aws_kms_key.nucleus.arn

  tags = { Name = "${local.name_prefix}-lambda-dlq" }
}

# ── Lambda Layer: Shared utilities ───────────────────────────────────────────

resource "aws_lambda_layer_version" "nucleus_utils" {
  layer_name          = "${local.name_prefix}-utils"
  description         = "Shared Python utilities for Nucleus Lambda functions"
  compatible_runtimes = ["python3.12"]

  # Placeholder — package during CI/CD
  filename = "${path.root}/../lambda/nucleus-utils-layer.zip"

  lifecycle {
    ignore_changes = [filename, source_code_hash]
  }
}

# ── CloudWatch Log Groups for Lambda ──────────────────────────────────────────

resource "aws_cloudwatch_log_group" "lambda_auto_remediation" {
  name              = "/aws/lambda/${local.name_prefix}-auto-remediation"
  retention_in_days = 30
}

resource "aws_cloudwatch_log_group" "lambda_event_processor" {
  name              = "/aws/lambda/${local.name_prefix}-event-processor"
  retention_in_days = 30
}
