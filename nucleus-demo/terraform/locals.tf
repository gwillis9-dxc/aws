locals {
  name_prefix = "${var.project_name}-${var.environment}"

  azs = slice(data.aws_availability_zones.available.names, 0, 3)

  # Common tags applied to all resources (supplements provider default_tags)
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
  }

  # EKS node group names
  managed_node_group_name        = "${local.name_prefix}-ng"
  managed_node_group_iam_role    = "${local.name_prefix}-ng-role"
  launch_template_name           = "${local.name_prefix}-launch-template"

  # CodeBuild log group
  codebuild_log_group = "/aws/codebuild/${local.name_prefix}"

  # Aurora
  aurora_cluster_identifier = "${local.name_prefix}-aurora"

  # ElastiCache
  redis_cluster_id = "${local.name_prefix}-redis"

  # Nucleus service ports
  nucleus_ports = {
    core   = 8080
    api    = 8081
    ui     = 3000
    worker = 8082
    agent  = 8083
  }
}
