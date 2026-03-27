# ─────────────────────────────────────────────────────────────────────────────
# RDS Aurora PostgreSQL — Nucleus Operational Database
#
# Stores: service catalogue, CMDB records, workflow state, user data
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_rds_cluster" "nucleus" {
  cluster_identifier = local.aurora_cluster_identifier
  engine             = "aurora-postgresql"
  engine_mode        = "provisioned"
  engine_version     = "15.4"

  database_name   = var.db_name
  master_username = var.db_username
  manage_master_user_password = true # stores in Secrets Manager automatically
  master_user_secret_kms_key_id = aws_kms_key.nucleus.arn

  db_subnet_group_name   = aws_db_subnet_group.nucleus.name
  vpc_security_group_ids = [aws_security_group.rds.id]

  storage_encrypted = true
  kms_key_id        = aws_kms_key.nucleus.arn

  backup_retention_period   = 7
  preferred_backup_window   = "02:00-03:00"
  preferred_maintenance_window = "sun:04:00-sun:05:00"

  deletion_protection = false # set true for non-demo
  skip_final_snapshot = true  # set false for non-demo

  enabled_cloudwatch_logs_exports = ["postgresql"]

  serverlessv2_scaling_configuration {
    min_capacity = 0.5
    max_capacity = 4.0
  }

  tags = { Name = local.aurora_cluster_identifier }
}

resource "aws_rds_cluster_instance" "nucleus" {
  count = var.db_instance_count

  identifier         = "${local.aurora_cluster_identifier}-${count.index + 1}"
  cluster_identifier = aws_rds_cluster.nucleus.id
  instance_class     = "db.serverless"
  engine             = aws_rds_cluster.nucleus.engine
  engine_version     = aws_rds_cluster.nucleus.engine_version

  monitoring_interval = 60
  monitoring_role_arn = aws_iam_role.rds_monitoring.arn

  performance_insights_enabled          = true
  performance_insights_kms_key_id       = aws_kms_key.nucleus.arn
  performance_insights_retention_period = 7

  auto_minor_version_upgrade = true

  tags = {
    Name = "${local.aurora_cluster_identifier}-instance-${count.index + 1}"
    Role = count.index == 0 ? "writer" : "reader"
  }
}

# RDS Enhanced Monitoring role
resource "aws_iam_role" "rds_monitoring" {
  name = "${local.name_prefix}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "monitoring.rds.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  role       = aws_iam_role.rds_monitoring.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# CloudWatch alarms for Aurora
resource "aws_cloudwatch_metric_alarm" "aurora_cpu" {
  alarm_name          = "${local.aurora_cluster_identifier}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Aurora CPU > 80%"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    DBClusterIdentifier = aws_rds_cluster.nucleus.cluster_identifier
  }
}

resource "aws_cloudwatch_metric_alarm" "aurora_connections" {
  alarm_name          = "${local.aurora_cluster_identifier}-high-connections"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 60
  statistic           = "Sum"
  threshold           = 800
  alarm_description   = "Aurora connection count > 800"
  alarm_actions       = [aws_sns_topic.nucleus_notifications.arn]

  dimensions = {
    DBClusterIdentifier = aws_rds_cluster.nucleus.cluster_identifier
  }
}
