# ─────────────────────────────────────────────────────────────────────────────
# CloudWatch — Nucleus Observability
#
# Includes:
#   - Composite dashboard (EKS, RDS, Redis, Pipeline, App)
#   - SNS topic for alarm routing
#   - Log metric filters for error rate tracking
#   - Composite alarms for high-level SLA view
# ─────────────────────────────────────────────────────────────────────────────

# ── SNS: Notification Hub ─────────────────────────────────────────────────────

resource "aws_sns_topic" "nucleus_notifications" {
  name              = "${local.name_prefix}-notifications"
  kms_master_key_id = aws_kms_key.nucleus.arn

  tags = { Name = "${local.name_prefix}-notifications" }
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.nucleus_notifications.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ── Application Log Groups ────────────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "nucleus_app" {
  for_each = {
    core   = "/nucleus/app/core"
    api    = "/nucleus/app/api"
    ui     = "/nucleus/app/ui"
    worker = "/nucleus/app/worker"
    agent  = "/nucleus/app/agent"
  }

  name              = each.value
  retention_in_days = 30
}

# ── Log Metric Filters ────────────────────────────────────────────────────────

resource "aws_cloudwatch_log_metric_filter" "api_errors" {
  name           = "${local.name_prefix}-api-errors"
  pattern        = "[timestamp, requestId, level=\"ERROR\", ...]"
  log_group_name = aws_cloudwatch_log_group.nucleus_app["api"].name

  metric_transformation {
    name          = "NucleusApiErrorCount"
    namespace     = "Nucleus/Application"
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

resource "aws_cloudwatch_log_metric_filter" "core_errors" {
  name           = "${local.name_prefix}-core-errors"
  pattern        = "[timestamp, requestId, level=\"ERROR\", ...]"
  log_group_name = aws_cloudwatch_log_group.nucleus_app["core"].name

  metric_transformation {
    name          = "NucleusCoreErrorCount"
    namespace     = "Nucleus/Application"
    value         = "1"
    default_value = "0"
    unit          = "Count"
  }
}

# ── CloudWatch Alarms ────────────────────────────────────────────────────────

resource "aws_cloudwatch_metric_alarm" "api_error_rate" {
  alarm_name          = "${local.name_prefix}-api-error-rate-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "NucleusApiErrorCount"
  namespace           = "Nucleus/Application"
  period              = 60
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Nucleus API error rate is too high"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]
  treat_missing_data  = "notBreaching"
}

resource "aws_cloudwatch_metric_alarm" "eks_node_cpu" {
  alarm_name          = "${local.name_prefix}-eks-node-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "node_cpu_utilization"
  namespace           = "ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "EKS node CPU utilization > 80%"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    ClusterName = var.cluster_name
  }
}

resource "aws_cloudwatch_metric_alarm" "eks_node_memory" {
  alarm_name          = "${local.name_prefix}-eks-node-memory-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "node_memory_utilization"
  namespace           = "ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = 85
  alarm_description   = "EKS node memory utilization > 85%"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    ClusterName = var.cluster_name
  }
}

resource "aws_cloudwatch_metric_alarm" "pipeline_failed" {
  alarm_name          = "${local.name_prefix}-pipeline-failed"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "FailedPipeline"
  namespace           = "AWS/CodePipeline"
  period              = 60
  statistic           = "Sum"
  threshold           = 1
  alarm_description   = "Nucleus CI/CD pipeline execution failed"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    PipelineName = aws_codepipeline.nucleus_platform.name
  }
}

# ── Composite Alarm: Nucleus SLA ──────────────────────────────────────────────

resource "aws_cloudwatch_composite_alarm" "nucleus_sla" {
  alarm_name        = "${local.name_prefix}-sla-breach"
  alarm_description = "Composite: any Nucleus SLA-critical alarm has fired"

  alarm_rule = join(" OR ", [
    "ALARM(${aws_cloudwatch_metric_alarm.api_error_rate.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.eks_node_cpu.alarm_name})",
    "ALARM(${aws_cloudwatch_metric_alarm.aurora_cpu.alarm_name})",
  ])

  alarm_actions = [aws_sns_topic.nucleus_notifications.arn]
}

# ── CloudWatch Dashboard ──────────────────────────────────────────────────────

resource "aws_cloudwatch_dashboard" "nucleus" {
  dashboard_name = "${local.name_prefix}-operations"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "text"
        x      = 0; y = 0; width = 24; height = 2
        properties = {
          markdown = "# DXC Nucleus Demo — Operations Dashboard\nReal-time visibility across all Nucleus platform components."
        }
      },
      # EKS Node CPU
      {
        type   = "metric"
        x      = 0; y = 2; width = 8; height = 6
        properties = {
          title  = "EKS Node CPU Utilization"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [[
            "ContainerInsights", "node_cpu_utilization",
            "ClusterName", var.cluster_name
          ]]
          period = 60
          stat   = "Average"
        }
      },
      # EKS Node Memory
      {
        type   = "metric"
        x      = 8; y = 2; width = 8; height = 6
        properties = {
          title  = "EKS Node Memory Utilization"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [[
            "ContainerInsights", "node_memory_utilization",
            "ClusterName", var.cluster_name
          ]]
          period = 60
          stat   = "Average"
        }
      },
      # API Error Count
      {
        type   = "metric"
        x      = 16; y = 2; width = 8; height = 6
        properties = {
          title  = "Nucleus API Errors"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [
            ["Nucleus/Application", "NucleusApiErrorCount"],
            ["Nucleus/Application", "NucleusCoreErrorCount"]
          ]
          period = 60
          stat   = "Sum"
        }
      },
      # Aurora CPU
      {
        type   = "metric"
        x      = 0; y = 8; width = 8; height = 6
        properties = {
          title  = "Aurora PostgreSQL CPU"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [[
            "AWS/RDS", "CPUUtilization",
            "DBClusterIdentifier", local.aurora_cluster_identifier
          ]]
          period = 60
          stat   = "Average"
        }
      },
      # Redis Memory
      {
        type   = "metric"
        x      = 8; y = 8; width = 8; height = 6
        properties = {
          title  = "ElastiCache Redis Memory"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [[
            "AWS/ElastiCache", "DatabaseMemoryUsagePercentage",
            "ReplicationGroupId", local.redis_cluster_id
          ]]
          period = 60
          stat   = "Average"
        }
      },
      # DynamoDB consumed capacity
      {
        type   = "metric"
        x      = 16; y = 8; width = 8; height = 6
        properties = {
          title  = "DynamoDB Consumed Read/Write"
          view   = "timeSeries"
          region = var.aws_region
          metrics = [
            ["AWS/DynamoDB", "ConsumedReadCapacityUnits", "TableName", aws_dynamodb_table.nucleus_events.name],
            ["AWS/DynamoDB", "ConsumedWriteCapacityUnits", "TableName", aws_dynamodb_table.nucleus_events.name]
          ]
          period = 60
          stat   = "Sum"
        }
      },
      # Alarm status widget
      {
        type   = "alarm"
        x      = 0; y = 14; width = 24; height = 4
        properties = {
          title  = "Nucleus Alarm Status"
          alarms = [
            aws_cloudwatch_metric_alarm.api_error_rate.arn,
            aws_cloudwatch_metric_alarm.eks_node_cpu.arn,
            aws_cloudwatch_metric_alarm.eks_node_memory.arn,
            aws_cloudwatch_metric_alarm.aurora_cpu.arn,
            aws_cloudwatch_metric_alarm.redis_memory.arn,
            aws_cloudwatch_metric_alarm.pipeline_failed.arn
          ]
        }
      }
    ]
  })
}

# ── CloudTrail ────────────────────────────────────────────────────────────────

resource "aws_cloudtrail" "nucleus" {
  name                          = "${local.name_prefix}-trail"
  s3_bucket_name                = aws_s3_bucket.nucleus["logs"].bucket
  s3_key_prefix                 = "cloudtrail"
  include_global_service_events = true
  is_multi_region_trail         = false
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.nucleus.arn

  cloud_watch_logs_group_arn = "${aws_cloudwatch_log_group.cloudtrail.arn}:*"
  cloud_watch_logs_role_arn  = aws_iam_role.cloudtrail.arn

  event_selector {
    read_write_type           = "All"
    include_management_events = true

    data_resource {
      type   = "AWS::S3::Object"
      values = ["arn:aws:s3:::${aws_s3_bucket.nucleus["config"].bucket}/"]
    }
  }

  tags = { Name = "${local.name_prefix}-trail" }
}

resource "aws_cloudwatch_log_group" "cloudtrail" {
  name              = "/aws/cloudtrail/${local.name_prefix}"
  retention_in_days = 90
}
