# ─────────────────────────────────────────────────────────────────────────────
# EventBridge — Nucleus Event-Driven Automation
#
# Rules:
#   - EKS pod failure → Lambda auto-remediation
#   - Security Hub finding → Lambda auto-remediation
#   - DynamoDB stream events → Lambda event processor
#   - Scheduled: nightly compliance report
#   - Scheduled: hourly health check
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_cloudwatch_event_bus" "nucleus" {
  name = "${local.name_prefix}-event-bus"

  tags = { Name = "${local.name_prefix}-event-bus" }
}

# ── Rule: EKS Pod Failure ─────────────────────────────────────────────────────

resource "aws_cloudwatch_event_rule" "eks_pod_failure" {
  name           = "${local.name_prefix}-eks-pod-failure"
  description    = "Trigger auto-remediation on EKS pod OOMKill or CrashLoopBackOff"
  event_bus_name = aws_cloudwatch_event_bus.nucleus.name

  event_pattern = jsonencode({
    source      = ["aws.containerinsights"]
    detail-type = ["EKS Pod Status Change"]
    detail = {
      clusterName = [var.cluster_name]
      reason      = ["OOMKilled", "CrashLoopBackOff", "Error"]
    }
  })
}

resource "aws_cloudwatch_event_target" "eks_pod_failure_remediation" {
  rule           = aws_cloudwatch_event_rule.eks_pod_failure.name
  event_bus_name = aws_cloudwatch_event_bus.nucleus.name
  target_id      = "AutoRemediation"
  arn            = aws_lambda_function.auto_remediation.arn
}

resource "aws_lambda_permission" "eks_pod_failure" {
  statement_id  = "AllowEventBridgeEksPodFailure"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_remediation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.eks_pod_failure.arn
}

# ── Rule: Security Hub Findings ───────────────────────────────────────────────

resource "aws_cloudwatch_event_rule" "security_hub_finding" {
  name        = "${local.name_prefix}-securityhub-finding"
  description = "Route HIGH/CRITICAL Security Hub findings to auto-remediation Lambda"

  event_pattern = jsonencode({
    source      = ["aws.securityhub"]
    detail-type = ["Security Hub Findings - Imported"]
    detail = {
      findings = {
        Severity = {
          Label = ["HIGH", "CRITICAL"]
        }
        WorkflowState = ["NEW"]
        RecordState   = ["ACTIVE"]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "security_hub_remediation" {
  rule      = aws_cloudwatch_event_rule.security_hub_finding.name
  target_id = "SecurityHubRemediation"
  arn       = aws_lambda_function.auto_remediation.arn
}

resource "aws_lambda_permission" "security_hub_finding" {
  statement_id  = "AllowEventBridgeSecurityHub"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.auto_remediation.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.security_hub_finding.arn
}

# ── Rule: Scheduled — Nightly Compliance Report ───────────────────────────────

resource "aws_cloudwatch_event_rule" "nightly_report" {
  name                = "${local.name_prefix}-nightly-report"
  description         = "Trigger nightly compliance and operations report generation"
  schedule_expression = "cron(0 1 * * ? *)" # 01:00 UTC every night
}

resource "aws_cloudwatch_event_target" "nightly_report" {
  rule      = aws_cloudwatch_event_rule.nightly_report.name
  target_id = "NightlyReport"
  arn       = aws_lambda_function.event_processor.arn

  input = jsonencode({
    action  = "generate_compliance_report"
    bucket  = aws_s3_bucket.nucleus["reports"].bucket
    prefix  = "compliance/"
  })
}

resource "aws_lambda_permission" "nightly_report" {
  statement_id  = "AllowEventBridgeNightlyReport"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.event_processor.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.nightly_report.arn
}

# ── Rule: Scheduled — Hourly Health Check ─────────────────────────────────────

resource "aws_cloudwatch_event_rule" "hourly_health" {
  name                = "${local.name_prefix}-hourly-health"
  description         = "Hourly Nucleus platform health check"
  schedule_expression = "rate(1 hour)"
}

resource "aws_cloudwatch_event_target" "hourly_health" {
  rule      = aws_cloudwatch_event_rule.hourly_health.name
  target_id = "HourlyHealth"
  arn       = aws_lambda_function.event_processor.arn

  input = jsonencode({
    action = "health_check"
  })
}

resource "aws_lambda_permission" "hourly_health" {
  statement_id  = "AllowEventBridgeHourlyHealth"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.event_processor.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.hourly_health.arn
}

# ── Rule: CodePipeline State Change → SNS ─────────────────────────────────────

resource "aws_cloudwatch_event_rule" "pipeline_state" {
  name        = "${local.name_prefix}-pipeline-state"
  description = "Notify on pipeline FAILED or SUCCEEDED"

  event_pattern = jsonencode({
    source      = ["aws.codepipeline"]
    detail-type = ["CodePipeline Pipeline Execution State Change"]
    detail = {
      pipeline = [aws_codepipeline.nucleus_platform.name]
      state    = ["FAILED", "SUCCEEDED"]
    }
  })
}

resource "aws_cloudwatch_event_target" "pipeline_state_sns" {
  rule      = aws_cloudwatch_event_rule.pipeline_state.name
  target_id = "PipelineStateSNS"
  arn       = aws_sns_topic.nucleus_notifications.arn
}
