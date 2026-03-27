# ─────────────────────────────────────────────────────────────────────────────
# Secrets Manager — Nucleus Secrets
# ─────────────────────────────────────────────────────────────────────────────

# KMS key for encrypting all Nucleus secrets and data at rest
resource "aws_kms_key" "nucleus" {
  description             = "Nucleus demo KMS key — encrypts S3, RDS, DynamoDB, Secrets Manager"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  tags = { Name = "${local.name_prefix}-kms-key" }
}

resource "aws_kms_alias" "nucleus" {
  name          = "alias/${local.name_prefix}"
  target_key_id = aws_kms_key.nucleus.key_id
}

# ── Nucleus API signing secret ────────────────────────────────────────────────

resource "random_password" "api_signing_secret" {
  length  = 64
  special = true
}

resource "aws_secretsmanager_secret" "api_signing_secret" {
  name                    = "${local.name_prefix}/api/signing-secret"
  description             = "JWT signing secret for Nucleus API"
  kms_key_id              = aws_kms_key.nucleus.arn
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "api_signing_secret" {
  secret_id     = aws_secretsmanager_secret.api_signing_secret.id
  secret_string = random_password.api_signing_secret.result
}

# ── Nucleus Service Account credentials ──────────────────────────────────────

resource "aws_secretsmanager_secret" "service_credentials" {
  for_each = toset(["core", "api", "worker", "agent"])

  name                    = "${local.name_prefix}/service/${each.key}/credentials"
  description             = "Service account credentials for Nucleus ${each.key}"
  kms_key_id              = aws_kms_key.nucleus.arn
  recovery_window_in_days = 0
}

resource "random_password" "service_passwords" {
  for_each = toset(["core", "api", "worker", "agent"])
  length   = 32
  special  = false
}

resource "aws_secretsmanager_secret_version" "service_credentials" {
  for_each  = aws_secretsmanager_secret.service_credentials
  secret_id = each.value.id

  secret_string = jsonencode({
    username = "nucleus-${each.key}"
    password = random_password.service_passwords[each.key].result
  })
}

# ── Rotation: API signing secret ──────────────────────────────────────────────
# (Rotation Lambda can be added when SSM automation is wired in)

resource "aws_secretsmanager_secret_rotation" "api_signing_secret" {
  secret_id           = aws_secretsmanager_secret.api_signing_secret.id
  rotation_lambda_arn = aws_lambda_function.event_processor.arn # reuse for demo

  rotation_rules {
    automatically_after_days = 30
  }

  depends_on = [aws_lambda_function.event_processor]
}
