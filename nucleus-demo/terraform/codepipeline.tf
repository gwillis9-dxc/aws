# ─────────────────────────────────────────────────────────────────────────────
# CodePipeline — Nucleus CI/CD Pipeline
#
# Stages:
#   1. Source    → CodeCommit (nucleus-platform, main branch)
#   2. Build     → CodeBuild: unit tests + Docker build + ECR push
#   3. Scan      → CodeBuild: Trivy security scan (gate)
#   4. Approve   → Manual approval (optional, gated by SNS notification)
#   5. Deploy    → CodeBuild: Helm upgrade to EKS
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_codepipeline" "nucleus_platform" {
  name     = "${local.name_prefix}-platform-pipeline"
  role_arn = aws_iam_role.codepipeline.arn

  artifact_store {
    location = aws_s3_bucket.pipeline_artifacts.bucket
    type     = "S3"

    encryption_key {
      id   = aws_kms_key.nucleus.arn
      type = "KMS"
    }
  }

  stage {
    name = "Source"

    action {
      name             = "NucleusPlatformSource"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeCommit"
      version          = "1"
      output_artifacts = ["source_output"]

      configuration = {
        RepositoryName       = aws_codecommit_repository.nucleus["nucleus-platform"].repository_name
        BranchName           = "main"
        OutputArtifactFormat = "CODE_ZIP"
        PollForSourceChanges = "false" # driven by EventBridge
      }
    }
  }

  stage {
    name = "Build"

    action {
      name             = "BuildAndPush"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["source_output"]
      output_artifacts = ["build_output"]

      configuration = {
        ProjectName = aws_codebuild_project.nucleus_build.name
      }
    }
  }

  stage {
    name = "SecurityScan"

    action {
      name            = "TrivyScan"
      category        = "Build"
      owner           = "AWS"
      provider        = "CodeBuild"
      version         = "1"
      input_artifacts = ["build_output"]

      configuration = {
        ProjectName = aws_codebuild_project.nucleus_scan.name
      }
    }
  }

  stage {
    name = "Approve"

    action {
      name     = "ManualApproval"
      category = "Approval"
      owner    = "AWS"
      provider = "Manual"
      version  = "1"

      configuration = {
        NotificationArn = aws_sns_topic.nucleus_notifications.arn
        CustomData      = "Please review the security scan results and approve deployment to ${var.environment}."
        ExternalEntityLink = "https://${var.aws_region}.console.aws.amazon.com/codesuite/codepipeline/pipelines/${local.name_prefix}-platform-pipeline/view"
      }
    }
  }

  stage {
    name = "Deploy"

    action {
      name            = "DeployToEKS"
      category        = "Build"
      owner           = "AWS"
      provider        = "CodeBuild"
      version         = "1"
      input_artifacts = ["build_output"]

      configuration = {
        ProjectName = aws_codebuild_project.nucleus_deploy.name
      }
    }
  }

  tags = { Name = "${local.name_prefix}-platform-pipeline" }
}

# ── S3: Pipeline Artifacts ────────────────────────────────────────────────────

resource "aws_s3_bucket" "pipeline_artifacts" {
  bucket        = "${local.name_prefix}-pipeline-artifacts-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.nucleus.arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "pipeline_artifacts" {
  bucket                  = aws_s3_bucket.pipeline_artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "pipeline_artifacts" {
  bucket = aws_s3_bucket.pipeline_artifacts.id

  rule {
    id     = "expire-old-artifacts"
    status = "Enabled"
    expiration { days = 30 }
  }
}

# ── S3: CodeBuild Artifacts ───────────────────────────────────────────────────

resource "aws_s3_bucket" "build_artifacts" {
  bucket        = "${local.name_prefix}-build-artifacts-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_versioning" "build_artifacts" {
  bucket = aws_s3_bucket.build_artifacts.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "build_artifacts" {
  bucket = aws_s3_bucket.build_artifacts.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.nucleus.arn
    }
  }
}

resource "aws_s3_bucket_public_access_block" "build_artifacts" {
  bucket                  = aws_s3_bucket.build_artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
