# ─────────────────────────────────────────────────────────────────────────────
# DynamoDB — Nucleus Event Store & Audit Log
#
# Tables:
#   nucleus-events   → operational events, alerts, ITSM tickets
#   nucleus-audit    → immutable audit trail (CloudTrail complement)
#   nucleus-sessions → user/API session store
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_dynamodb_table" "nucleus_events" {
  name         = "${local.name_prefix}-events"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "eventId"
  range_key    = "timestamp"

  attribute {
    name = "eventId"
    type = "S"
  }

  attribute {
    name = "timestamp"
    type = "S"
  }

  attribute {
    name = "serviceId"
    type = "S"
  }

  attribute {
    name = "severity"
    type = "S"
  }

  global_secondary_index {
    name            = "ServiceIndex"
    hash_key        = "serviceId"
    range_key       = "timestamp"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "SeverityIndex"
    hash_key        = "severity"
    range_key       = "timestamp"
    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.nucleus.arn
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  stream_enabled   = true
  stream_view_type = "NEW_AND_OLD_IMAGES"

  tags = { Name = "${local.name_prefix}-events" }
}

resource "aws_dynamodb_table" "nucleus_audit" {
  name         = "${local.name_prefix}-audit"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "auditId"
  range_key    = "createdAt"

  attribute {
    name = "auditId"
    type = "S"
  }

  attribute {
    name = "createdAt"
    type = "S"
  }

  attribute {
    name = "userId"
    type = "S"
  }

  attribute {
    name = "resourceType"
    type = "S"
  }

  global_secondary_index {
    name            = "UserAuditIndex"
    hash_key        = "userId"
    range_key       = "createdAt"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "ResourceTypeIndex"
    hash_key        = "resourceType"
    range_key       = "createdAt"
    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.nucleus.arn
  }

  tags = { Name = "${local.name_prefix}-audit" }
}

resource "aws_dynamodb_table" "nucleus_sessions" {
  name         = "${local.name_prefix}-sessions"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "sessionId"

  attribute {
    name = "sessionId"
    type = "S"
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = aws_kms_key.nucleus.arn
  }

  ttl {
    attribute_name = "expiresAt"
    enabled        = true
  }

  tags = { Name = "${local.name_prefix}-sessions" }
}
