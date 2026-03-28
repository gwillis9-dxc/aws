# ─────────────────────────────────────────────────────────────────────────────
# API Gateway — Nucleus REST API
#
# Exposes Nucleus microservices to internal consumers with:
#   - IAM + Cognito authorisation
#   - Request validation
#   - Usage plans and API keys
#   - WAF association
#   - CloudWatch access logging
# ─────────────────────────────────────────────────────────────────────────────

resource "aws_api_gateway_rest_api" "nucleus" {
  name        = "${local.name_prefix}-api"
  description = "DXC Nucleus Platform REST API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = { Name = "${local.name_prefix}-api" }
}

# ── Resources & Methods ───────────────────────────────────────────────────────

# /v1
resource "aws_api_gateway_resource" "v1" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  parent_id   = aws_api_gateway_rest_api.nucleus.root_resource_id
  path_part   = "v1"
}

# /v1/events
resource "aws_api_gateway_resource" "events" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "events"
}

# POST /v1/events
resource "aws_api_gateway_method" "events_post" {
  rest_api_id      = aws_api_gateway_rest_api.nucleus.id
  resource_id      = aws_api_gateway_resource.events.id
  http_method      = "POST"
  authorization    = "AWS_IAM"
  api_key_required = true

  request_validator_id = aws_api_gateway_request_validator.nucleus.id

  request_models = {
    "application/json" = aws_api_gateway_model.event.name
  }
}

resource "aws_api_gateway_integration" "events_post" {
  rest_api_id             = aws_api_gateway_rest_api.nucleus.id
  resource_id             = aws_api_gateway_resource.events.id
  http_method             = aws_api_gateway_method.events_post.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.event_processor.invoke_arn
}

# GET /v1/events
resource "aws_api_gateway_method" "events_get" {
  rest_api_id      = aws_api_gateway_rest_api.nucleus.id
  resource_id      = aws_api_gateway_resource.events.id
  http_method      = "GET"
  authorization    = "AWS_IAM"
  api_key_required = true
}

resource "aws_api_gateway_integration" "events_get" {
  rest_api_id             = aws_api_gateway_rest_api.nucleus.id
  resource_id             = aws_api_gateway_resource.events.id
  http_method             = aws_api_gateway_method.events_get.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = aws_lambda_function.event_processor.invoke_arn
}

# /v1/health
resource "aws_api_gateway_resource" "health" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "health"
}

resource "aws_api_gateway_method" "health_get" {
  rest_api_id   = aws_api_gateway_rest_api.nucleus.id
  resource_id   = aws_api_gateway_resource.health.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "health_get" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  resource_id = aws_api_gateway_resource.health.id
  http_method = aws_api_gateway_method.health_get.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "health_200" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  resource_id = aws_api_gateway_resource.health.id
  http_method = aws_api_gateway_method.health_get.http_method
  status_code = "200"
}

resource "aws_api_gateway_integration_response" "health_200" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id
  resource_id = aws_api_gateway_resource.health.id
  http_method = aws_api_gateway_method.health_get.http_method
  status_code = aws_api_gateway_method_response.health_200.status_code

  response_templates = {
    "application/json" = "{\"status\": \"healthy\", \"service\": \"nucleus-demo\"}"
  }
}

# ── Request Validator ─────────────────────────────────────────────────────────

resource "aws_api_gateway_request_validator" "nucleus" {
  name                        = "${local.name_prefix}-validator"
  rest_api_id                 = aws_api_gateway_rest_api.nucleus.id
  validate_request_body       = true
  validate_request_parameters = true
}

# ── Event Model (JSON Schema) ─────────────────────────────────────────────────

resource "aws_api_gateway_model" "event" {
  rest_api_id  = aws_api_gateway_rest_api.nucleus.id
  name         = "NucleusEvent"
  content_type = "application/json"

  schema = jsonencode({
    "$schema" = "http://json-schema.org/draft-04/schema#"
    title     = "NucleusEvent"
    type      = "object"
    required  = ["eventType", "serviceId", "severity", "message"]
    properties = {
      eventType = { type = "string" }
      serviceId = { type = "string" }
      severity  = { type = "string", enum = ["LOW", "MEDIUM", "HIGH", "CRITICAL"] }
      message   = { type = "string" }
      metadata  = { type = "object" }
    }
  })
}

# ── Deployment & Stage ────────────────────────────────────────────────────────

resource "aws_api_gateway_deployment" "nucleus" {
  rest_api_id = aws_api_gateway_rest_api.nucleus.id

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.events_post,
    aws_api_gateway_integration.events_get,
    aws_api_gateway_integration.health_get
  ]
}

resource "aws_api_gateway_stage" "nucleus" {
  deployment_id        = aws_api_gateway_deployment.nucleus.id
  rest_api_id          = aws_api_gateway_rest_api.nucleus.id
  stage_name           = var.environment
  xray_tracing_enabled = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway.arn
    format = jsonencode({
      requestId      = "$context.requestId"
      ip             = "$context.identity.sourceIp"
      caller         = "$context.identity.caller"
      user           = "$context.identity.user"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      resourcePath   = "$context.resourcePath"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }

  tags = { Name = "${local.name_prefix}-api-stage" }
}

resource "aws_cloudwatch_log_group" "api_gateway" {
  name              = "/aws/apigateway/${local.name_prefix}"
  retention_in_days = 14
}

# ── Usage Plan & API Key ──────────────────────────────────────────────────────

resource "aws_api_gateway_usage_plan" "nucleus" {
  name        = "${local.name_prefix}-usage-plan"
  description = "Nucleus platform API usage plan"

  api_stages {
    api_id = aws_api_gateway_rest_api.nucleus.id
    stage  = aws_api_gateway_stage.nucleus.stage_name
  }

  quota_settings {
    limit  = 10000
    period = "DAY"
  }

  throttle_settings {
    burst_limit = 200
    rate_limit  = 100
  }
}

resource "aws_api_gateway_api_key" "nucleus" {
  name        = "${local.name_prefix}-api-key"
  description = "Nucleus demo API key for internal consumers"
  enabled     = true
}

resource "aws_api_gateway_usage_plan_key" "nucleus" {
  key_id        = aws_api_gateway_api_key.nucleus.id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.nucleus.id
}

# Store API key value in Secrets Manager
resource "aws_secretsmanager_secret" "api_key" {
  name                    = "${local.name_prefix}/api/gateway-key"
  description             = "Nucleus API Gateway key"
  kms_key_id              = aws_kms_key.nucleus.arn
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "api_key" {
  secret_id     = aws_secretsmanager_secret.api_key.id
  secret_string = aws_api_gateway_api_key.nucleus.value
}

# ── Lambda permission for API Gateway ────────────────────────────────────────

resource "aws_lambda_permission" "api_gateway_event_processor" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.event_processor.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.nucleus.execution_arn}/*"
}

# ── WAF Association ───────────────────────────────────────────────────────────

resource "aws_wafv2_web_acl_association" "api_gateway" {
  resource_arn = aws_api_gateway_stage.nucleus.arn
  web_acl_arn  = aws_wafv2_web_acl.nucleus.arn
}
