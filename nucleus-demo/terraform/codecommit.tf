# ─────────────────────────────────────────────────────────────────────────────
# CodeCommit — Nucleus AWS Git Repositories
#
# Three repos:
#   nucleus-platform       → microservice application code
#   nucleus-config         → GitOps / Kubernetes manifests
#   nucleus-infrastructure → Terraform IaC (this codebase)
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_codecommit_repository" "nucleus" {
  for_each = var.codecommit_repos

  repository_name = each.key
  description     = each.value.description
  default_branch  = each.value.default_branch

  tags = { Name = each.key }
}

# ── Notification Rule — PR events → SNS ─────────────────────────────────────

resource "aws_codestarnotifications_notification_rule" "codecommit" {
  for_each = aws_codecommit_repository.nucleus

  name        = "${each.key}-notifications"
  detail_type = "FULL"
  resource    = each.value.arn

  event_type_ids = [
    "codecommit-repository-pull-request-created",
    "codecommit-repository-pull-request-merged",
    "codecommit-repository-comments-on-pull-requests",
    "codecommit-repository-branches-and-tags-created",
  ]

  target {
    address = aws_sns_topic.nucleus_notifications.arn
    type    = "SNS"
  }
}

# ── CloudWatch Events: trigger pipeline on push to main ──────────────────────

resource "aws_cloudwatch_event_rule" "codecommit_push" {
  name        = "${local.name_prefix}-codecommit-push"
  description = "Trigger Nucleus pipeline on push to main branch"

  event_pattern = jsonencode({
    source      = ["aws.codecommit"]
    detail-type = ["CodeCommit Repository State Change"]
    resources   = [aws_codecommit_repository.nucleus["nucleus-platform"].arn]
    detail = {
      event         = ["referenceUpdated", "referenceCreated"]
      referenceType = ["branch"]
      referenceName = ["main"]
    }
  })
}

resource "aws_cloudwatch_event_target" "codecommit_push_pipeline" {
  rule      = aws_cloudwatch_event_rule.codecommit_push.name
  target_id = "NucleusPipeline"
  arn       = aws_codepipeline.nucleus_platform.arn
  role_arn  = aws_iam_role.eventbridge_pipeline.arn
}
