# ─── VPC ─────────────────────────────────────────────────────────────────────

output "vpc_id" {
  description = "ID of the Nucleus VPC"
  value       = aws_vpc.nucleus.id
}

output "private_subnet_ids" {
  description = "Private subnet IDs used by EKS nodes"
  value       = aws_subnet.private[*].id
}

# ─── EKS ─────────────────────────────────────────────────────────────────────

output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.eks.cluster_endpoint
  sensitive   = true
}

output "cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data for the cluster"
  value       = module.eks.cluster_certificate_authority_data
  sensitive   = true
}

output "kubeconfig_command" {
  description = "AWS CLI command to update local kubeconfig"
  value       = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.aws_region}"
}

# ─── ECR ─────────────────────────────────────────────────────────────────────

output "ecr_repository_urls" {
  description = "Map of ECR repository names to their URLs"
  value       = { for name, repo in aws_ecr_repository.nucleus : name => repo.repository_url }
}

# ─── CodeCommit ──────────────────────────────────────────────────────────────

output "codecommit_clone_urls_https" {
  description = "HTTPS clone URLs for all CodeCommit repositories"
  value       = { for name, repo in aws_codecommit_repository.nucleus : name => repo.clone_url_http }
}

output "codecommit_clone_urls_ssh" {
  description = "SSH clone URLs for all CodeCommit repositories"
  value       = { for name, repo in aws_codecommit_repository.nucleus : name => repo.clone_url_ssh }
}

# ─── CI/CD ───────────────────────────────────────────────────────────────────

output "codepipeline_name" {
  description = "Name of the main Nucleus CI/CD pipeline"
  value       = aws_codepipeline.nucleus_platform.name
}

output "codepipeline_artifact_bucket" {
  description = "S3 bucket used for CodePipeline artifacts"
  value       = aws_s3_bucket.pipeline_artifacts.bucket
}

# ─── Database ────────────────────────────────────────────────────────────────

output "aurora_cluster_endpoint" {
  description = "Aurora cluster writer endpoint"
  value       = aws_rds_cluster.nucleus.endpoint
  sensitive   = true
}

output "aurora_reader_endpoint" {
  description = "Aurora cluster reader endpoint (load-balanced)"
  value       = aws_rds_cluster.nucleus.reader_endpoint
  sensitive   = true
}

output "redis_primary_endpoint" {
  description = "ElastiCache Redis primary endpoint"
  value       = aws_elasticache_replication_group.nucleus.primary_endpoint_address
  sensitive   = true
}

# ─── DynamoDB ────────────────────────────────────────────────────────────────

output "dynamodb_events_table" {
  description = "Name of the DynamoDB events table"
  value       = aws_dynamodb_table.nucleus_events.name
}

output "dynamodb_audit_table" {
  description = "Name of the DynamoDB audit log table"
  value       = aws_dynamodb_table.nucleus_audit.name
}

# ─── API Gateway ─────────────────────────────────────────────────────────────

output "api_gateway_invoke_url" {
  description = "Invoke URL for the Nucleus REST API"
  value       = aws_api_gateway_stage.nucleus.invoke_url
}

# ─── CloudWatch ──────────────────────────────────────────────────────────────

output "cloudwatch_dashboard_url" {
  description = "URL to the Nucleus CloudWatch dashboard"
  value       = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.nucleus.dashboard_name}"
}

# ─── App Mesh ────────────────────────────────────────────────────────────────

output "app_mesh_name" {
  description = "Name of the AWS App Mesh"
  value       = aws_appmesh_mesh.nucleus.name
}
