# ─────────────────────────────────────────────────────────────────────────────
# Security — Nucleus Demo Security Posture
#
# Services:
#   - AWS Security Hub  (centralised findings)
#   - Amazon GuardDuty  (threat detection)
#   - AWS Config        (compliance rules)
#   - AWS WAF v2        (web application firewall on ALB)
# ─────────────────────────────────────────────────────────────────────────────

# ── Security Hub ──────────────────────────────────────────────────────────────

resource "aws_securityhub_account" "nucleus" {}

resource "aws_securityhub_standards_subscription" "aws_foundational" {
  standards_arn = "arn:aws:securityhub:${var.aws_region}::standards/aws-foundational-security-best-practices/v/1.0.0"
  depends_on    = [aws_securityhub_account.nucleus]
}

resource "aws_securityhub_standards_subscription" "cis" {
  standards_arn = "arn:aws:securityhub:::ruleset/cis-aws-foundations-benchmark/v/1.2.0"
  depends_on    = [aws_securityhub_account.nucleus]
}

# ── GuardDuty ─────────────────────────────────────────────────────────────────

resource "aws_guardduty_detector" "nucleus" {
  enable = true

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = true
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = true
        }
      }
    }
  }

  tags = { Name = "${local.name_prefix}-guardduty" }
}

# ── AWS Config ────────────────────────────────────────────────────────────────

resource "aws_config_configuration_recorder" "nucleus" {
  name     = "${local.name_prefix}-config-recorder"
  role_arn = aws_iam_role.config.arn

  recording_group {
    all_supported                 = true
    include_global_resource_types = true
  }
}

resource "aws_config_delivery_channel" "nucleus" {
  name           = "${local.name_prefix}-config-channel"
  s3_bucket_name = aws_s3_bucket.nucleus["logs"].bucket
  s3_key_prefix  = "config"

  snapshot_delivery_properties {
    delivery_frequency = "TwentyFour_Hours"
  }

  depends_on = [aws_config_configuration_recorder.nucleus]
}

resource "aws_config_configuration_recorder_status" "nucleus" {
  name       = aws_config_configuration_recorder.nucleus.name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.nucleus]
}

resource "aws_iam_role" "config" {
  name = "${local.name_prefix}-config-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "config.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "config" {
  role       = aws_iam_role.config.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWS_ConfigRole"
}

# Config managed rules — key compliance checks
resource "aws_config_config_rule" "eks_cluster_logging" {
  name        = "${local.name_prefix}-eks-cluster-logging"
  description = "Checks that EKS cluster logging is enabled"

  source {
    owner             = "AWS"
    source_identifier = "EKS_CLUSTER_LOGGING_ENABLED"
  }

  depends_on = [aws_config_configuration_recorder.nucleus]
}

resource "aws_config_config_rule" "rds_storage_encrypted" {
  name        = "${local.name_prefix}-rds-storage-encrypted"
  description = "Checks that RDS instances are encrypted at rest"

  source {
    owner             = "AWS"
    source_identifier = "RDS_STORAGE_ENCRYPTED"
  }

  depends_on = [aws_config_configuration_recorder.nucleus]
}

resource "aws_config_config_rule" "s3_bucket_public_access" {
  name        = "${local.name_prefix}-s3-no-public-access"
  description = "Checks that S3 buckets block public access"

  source {
    owner             = "AWS"
    source_identifier = "S3_BUCKET_LEVEL_PUBLIC_ACCESS_PROHIBITED"
  }

  depends_on = [aws_config_configuration_recorder.nucleus]
}

resource "aws_config_config_rule" "encrypted_volumes" {
  name        = "${local.name_prefix}-encrypted-volumes"
  description = "Checks that EBS volumes are encrypted"

  source {
    owner             = "AWS"
    source_identifier = "ENCRYPTED_VOLUMES"
  }

  depends_on = [aws_config_configuration_recorder.nucleus]
}

# ── WAF v2 ────────────────────────────────────────────────────────────────────

resource "aws_wafv2_web_acl" "nucleus" {
  name  = "${local.name_prefix}-web-acl"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  # AWS managed rules — common threats
  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 1

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name_prefix}-common-rules"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "AWSManagedRulesKnownBadInputsRuleSet"
    priority = 2

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name_prefix}-bad-inputs"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "RateLimitRule"
    priority = 3

    action { block {} }

    statement {
      rate_based_statement {
        limit              = 2000
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name_prefix}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${local.name_prefix}-web-acl"
    sampled_requests_enabled   = true
  }

  tags = { Name = "${local.name_prefix}-web-acl" }
}

resource "aws_cloudwatch_log_group" "waf" {
  name              = "aws-waf-logs-${local.name_prefix}"
  retention_in_days = 30
}

resource "aws_wafv2_web_acl_logging_configuration" "nucleus" {
  log_destination_configs = [aws_cloudwatch_log_group.waf.arn]
  resource_arn            = aws_wafv2_web_acl.nucleus.arn
}
