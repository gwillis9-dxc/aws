variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "eu-west-1"
}

variable "environment" {
  description = "Deployment environment (demo/dev/staging/prod)"
  type        = string
  default     = "demo"
}

variable "project_name" {
  description = "Project name used as a prefix for all resources"
  type        = string
  default     = "nucleus"
}

# ─── VPC ─────────────────────────────────────────────────────────────────────

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24", "10.0.13.0/24"]
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for isolated database subnets"
  type        = list(string)
  default     = ["10.0.21.0/24", "10.0.22.0/24", "10.0.23.0/24"]
}

# ─── EKS ─────────────────────────────────────────────────────────────────────

variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
  default     = "nucleus-demo-eks"
}

variable "kubernetes_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.29"
}

variable "node_instance_types" {
  description = "EC2 instance types for EKS managed node groups"
  type        = list(string)
  default     = ["m5.xlarge"]
}

variable "node_min_size" {
  description = "Minimum number of nodes in the managed node group"
  type        = number
  default     = 2
}

variable "node_max_size" {
  description = "Maximum number of nodes in the managed node group"
  type        = number
  default     = 6
}

variable "node_desired_size" {
  description = "Desired number of nodes in the managed node group"
  type        = number
  default     = 3
}

variable "node_disk_size" {
  description = "Disk size in GB for EKS nodes"
  type        = number
  default     = 50
}

# ─── RDS ─────────────────────────────────────────────────────────────────────

variable "db_name" {
  description = "Name of the Aurora PostgreSQL database"
  type        = string
  default     = "nucleus"
}

variable "db_username" {
  description = "Master username for the Aurora cluster"
  type        = string
  default     = "nucleus_admin"
  sensitive   = true
}

variable "db_instance_class" {
  description = "Instance class for Aurora cluster members"
  type        = string
  default     = "db.r6g.large"
}

variable "db_instance_count" {
  description = "Number of Aurora instances (writer + readers)"
  type        = number
  default     = 2
}

# ─── ElastiCache ─────────────────────────────────────────────────────────────

variable "redis_node_type" {
  description = "ElastiCache node type"
  type        = string
  default     = "cache.r6g.large"
}

variable "redis_num_cache_clusters" {
  description = "Number of cache clusters (primary + replicas)"
  type        = number
  default     = 2
}

# ─── CodeCommit / Pipeline ───────────────────────────────────────────────────

variable "codecommit_repos" {
  description = "Map of CodeCommit repositories to create"
  type = map(object({
    description     = string
    default_branch  = string
  }))
  default = {
    nucleus-platform = {
      description    = "DXC Nucleus platform microservices"
      default_branch = "main"
    }
    nucleus-config = {
      description    = "DXC Nucleus configuration and GitOps manifests"
      default_branch = "main"
    }
    nucleus-infrastructure = {
      description    = "DXC Nucleus Terraform infrastructure code"
      default_branch = "main"
    }
  }
}

# ─── ECR ─────────────────────────────────────────────────────────────────────

variable "ecr_repositories" {
  description = "List of ECR repositories to create"
  type        = list(string)
  default     = ["nucleus-core", "nucleus-api", "nucleus-ui", "nucleus-worker", "nucleus-agent"]
}

# ─── Alerting ────────────────────────────────────────────────────────────────

variable "alert_email" {
  description = "Email address to receive CloudWatch alarm notifications"
  type        = string
  default     = "nucleus-ops@dxc.com"
}
