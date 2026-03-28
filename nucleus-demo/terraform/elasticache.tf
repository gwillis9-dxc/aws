# ─────────────────────────────────────────────────────────────────────────────
# ElastiCache Redis — Nucleus Caching Layer
#
# Used for: API response caching, session data, pub/sub messaging
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_elasticache_subnet_group" "nucleus" {
  name        = "${local.name_prefix}-redis-subnet-group"
  subnet_ids  = aws_subnet.private[*].id
  description = "Subnet group for Nucleus ElastiCache Redis"
}

resource "aws_elasticache_parameter_group" "nucleus" {
  family      = "redis7"
  name        = "${local.name_prefix}-redis-params"
  description = "Nucleus Redis parameter group"

  parameter {
    name  = "maxmemory-policy"
    value = "allkeys-lru"
  }

  parameter {
    name  = "notify-keyspace-events"
    value = "Ex" # keyspace events for TTL expiry notifications
  }
}

resource "aws_elasticache_replication_group" "nucleus" {
  replication_group_id = local.redis_cluster_id
  description          = "Nucleus Redis replication group"

  node_type            = var.redis_node_type
  num_cache_clusters   = var.redis_num_cache_clusters
  port                 = 6379
  parameter_group_name = aws_elasticache_parameter_group.nucleus.name

  subnet_group_name  = aws_elasticache_subnet_group.nucleus.name
  security_group_ids = [aws_security_group.redis.id]

  engine_version             = "7.1"
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
  kms_key_id                 = aws_kms_key.nucleus.arn
  auth_token                 = random_password.redis_auth_token.result

  automatic_failover_enabled = true
  multi_az_enabled           = true

  snapshot_retention_limit = 1
  snapshot_window          = "03:00-04:00"
  maintenance_window       = "sun:05:00-sun:06:00"

  log_delivery_configuration {
    destination      = aws_cloudwatch_log_group.redis.name
    destination_type = "cloudwatch-logs"
    log_format       = "json"
    log_type         = "slow-log"
  }

  log_delivery_configuration {
    destination      = aws_cloudwatch_log_group.redis.name
    destination_type = "cloudwatch-logs"
    log_format       = "json"
    log_type         = "engine-log"
  }

  tags = { Name = local.redis_cluster_id }
}

resource "aws_cloudwatch_log_group" "redis" {
  name              = "/aws/elasticache/${local.redis_cluster_id}"
  retention_in_days = 7
}

resource "random_password" "redis_auth_token" {
  length  = 32
  special = false # Redis auth token disallows some special chars
}

resource "aws_secretsmanager_secret" "redis_auth_token" {
  name                    = "${local.name_prefix}/redis/auth-token"
  description             = "ElastiCache Redis auth token for Nucleus"
  kms_key_id              = aws_kms_key.nucleus.arn
  recovery_window_in_days = 0 # immediate deletion for demo
}

resource "aws_secretsmanager_secret_version" "redis_auth_token" {
  secret_id     = aws_secretsmanager_secret.redis_auth_token.id
  secret_string = random_password.redis_auth_token.result
}

# CloudWatch alarm for high cache memory
resource "aws_cloudwatch_metric_alarm" "redis_memory" {
  alarm_name          = "${local.redis_cluster_id}-high-memory"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseMemoryUsagePercentage"
  namespace           = "AWS/ElastiCache"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Redis memory usage > 80%"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    ReplicationGroupId = aws_elasticache_replication_group.nucleus.id
  }
}
