# ─────────────────────────────────────────────────────────────────────────────
# S3 — Nucleus Object Storage
#
# Buckets:
#   nucleus-config   → platform configuration, runbooks, playbooks
#   nucleus-logs     → application log archive
#   nucleus-reports  → compliance and operations reports
# ─────────────────────────────────────────────────────────────────────────────

locals {
  s3_buckets = {
    config  = "${local.name_prefix}-config-${data.aws_caller_identity.current.account_id}"
    logs    = "${local.name_prefix}-logs-${data.aws_caller_identity.current.account_id}"
    reports = "${local.name_prefix}-reports-${data.aws_caller_identity.current.account_id}"
  }
}

resource "aws_s3_bucket" "nucleus" {
  for_each      = local.s3_buckets
  bucket        = each.value
  force_destroy = true

  tags = { Name = each.value, Purpose = each.key }
}

resource "aws_s3_bucket_versioning" "nucleus" {
  for_each = aws_s3_bucket.nucleus
  bucket   = each.value.id

  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "nucleus" {
  for_each = aws_s3_bucket.nucleus
  bucket   = each.value.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.nucleus.arn
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "nucleus" {
  for_each = aws_s3_bucket.nucleus
  bucket   = each.value.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.nucleus["logs"].id

  rule {
    id     = "archive-logs"
    status = "Enabled"

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    expiration {
      days = 365
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "reports" {
  bucket = aws_s3_bucket.nucleus["reports"].id

  rule {
    id     = "archive-reports"
    status = "Enabled"

    transition {
      days          = 90
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 365
      storage_class = "GLACIER"
    }
  }
}

# S3 bucket notification → Lambda event processor for config changes
resource "aws_s3_bucket_notification" "config" {
  bucket = aws_s3_bucket.nucleus["config"].id

  lambda_function {
    lambda_function_arn = aws_lambda_function.event_processor.arn
    events              = ["s3:ObjectCreated:*", "s3:ObjectRemoved:*"]
    filter_prefix       = "configs/"
  }

  depends_on = [aws_lambda_permission.s3_event_processor]
}
