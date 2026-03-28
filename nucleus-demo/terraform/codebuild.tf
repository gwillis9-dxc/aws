# ─────────────────────────────────────────────────────────────────────────────
# CodeBuild — Nucleus Build Projects
#
# Projects:
#   nucleus-build   → lint, test, build Docker images, push to ECR
#   nucleus-deploy  → kubectl apply / Helm upgrade to EKS
#   nucleus-scan    → Trivy container security scan (gates the pipeline)
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_codebuild_project" "nucleus_build" {
  name          = "${local.name_prefix}-build"
  description   = "Build and push Nucleus Docker images to ECR"
  build_timeout = 20
  service_role  = aws_iam_role.codebuild.arn

  artifacts {
    type = "CODEPIPELINE"
  }

  cache {
    type  = "LOCAL"
    modes = ["LOCAL_DOCKER_LAYER_CACHE", "LOCAL_SOURCE_CACHE"]
  }

  environment {
    compute_type                = "BUILD_GENERAL1_MEDIUM"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = true # required for Docker-in-Docker

    environment_variable {
      name  = "AWS_ACCOUNT_ID"
      value = data.aws_caller_identity.current.account_id
    }
    environment_variable {
      name  = "AWS_REGION"
      value = var.aws_region
    }
    environment_variable {
      name  = "ECR_REGISTRY"
      value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
    }
    environment_variable {
      name  = "IMAGE_TAG_PREFIX"
      value = local.name_prefix
    }
    environment_variable {
      name  = "CLUSTER_NAME"
      value = var.cluster_name
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec/buildspec-build.yml"
  }

  logs_config {
    cloudwatch_logs {
      group_name  = local.codebuild_log_group
      stream_name = "build"
    }
    s3_logs {
      status   = "ENABLED"
      location = "${aws_s3_bucket.build_artifacts.bucket}/build-logs"
    }
  }

  vpc_config {
    vpc_id             = aws_vpc.nucleus.id
    subnets            = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.eks_nodes.id]
  }

  tags = { Name = "${local.name_prefix}-build" }
}

resource "aws_codebuild_project" "nucleus_scan" {
  name          = "${local.name_prefix}-security-scan"
  description   = "Trivy container security scan for Nucleus images"
  build_timeout = 15
  service_role  = aws_iam_role.codebuild.arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = false

    environment_variable {
      name  = "ECR_REGISTRY"
      value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
    }
    environment_variable {
      name  = "AWS_REGION"
      value = var.aws_region
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec/buildspec-scan.yml"
  }

  logs_config {
    cloudwatch_logs {
      group_name  = local.codebuild_log_group
      stream_name = "security-scan"
    }
  }

  tags = { Name = "${local.name_prefix}-scan" }
}

resource "aws_codebuild_project" "nucleus_deploy" {
  name          = "${local.name_prefix}-deploy"
  description   = "Deploy Nucleus services to EKS via Helm"
  build_timeout = 20
  service_role  = aws_iam_role.codebuild.arn

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = false

    environment_variable {
      name  = "CLUSTER_NAME"
      value = var.cluster_name
    }
    environment_variable {
      name  = "AWS_REGION"
      value = var.aws_region
    }
    environment_variable {
      name  = "ECR_REGISTRY"
      value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
    }
    environment_variable {
      name  = "ENVIRONMENT"
      value = var.environment
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec/buildspec-deploy.yml"
  }

  logs_config {
    cloudwatch_logs {
      group_name  = local.codebuild_log_group
      stream_name = "deploy"
    }
    s3_logs {
      status   = "ENABLED"
      location = "${aws_s3_bucket.build_artifacts.bucket}/deploy-logs"
    }
  }

  vpc_config {
    vpc_id             = aws_vpc.nucleus.id
    subnets            = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.eks_nodes.id]
  }

  tags = { Name = "${local.name_prefix}-deploy" }
}

# ── CodeBuild Log Group ───────────────────────────────────────────────────────

resource "aws_cloudwatch_log_group" "codebuild" {
  name              = local.codebuild_log_group
  retention_in_days = 14
}
