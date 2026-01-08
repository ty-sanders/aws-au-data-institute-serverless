# Slack Integration Module - Webhook Management and Notification System
# This module manages Slack webhook secrets and provides integration capabilities
# for Lambda functions to send analytics results to Slack channels.

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# AWS Secrets Manager secret for Slack webhook URL
resource "aws_secretsmanager_secret" "slack_webhook" {
  name                    = var.webhook_secret_name
  description             = "Slack webhook URL for ${var.slack_channel} channel"
  recovery_window_in_days = var.secret_recovery_window
  
  tags = merge(var.tags, {
    Name    = var.webhook_secret_name
    Purpose = "slack-webhook"
    Channel = var.slack_channel
  })
}

# Secret version (value must be provided externally)
resource "aws_secretsmanager_secret_version" "slack_webhook_version" {
  count         = var.webhook_url != "" ? 1 : 0
  secret_id     = aws_secretsmanager_secret.slack_webhook.id
  secret_string = var.webhook_url
}

# IAM policy document for Lambda functions to access the secret
data "aws_iam_policy_document" "slack_secret_access" {
  statement {
    sid    = "AllowSecretAccess"
    effect = "Allow"
    
    actions = [
      "secretsmanager:GetSecretValue"
    ]
    
    resources = [
      aws_secretsmanager_secret.slack_webhook.arn
    ]
    
    condition {
      test     = "StringEquals"
      variable = "secretsmanager:ResourceTag/Purpose"
      values   = ["slack-webhook"]
    }
  }
}

# IAM policy for Lambda functions
resource "aws_iam_policy" "slack_secret_access_policy" {
  name        = "${var.integration_name}-slack-secret-access"
  description = "Policy for accessing Slack webhook secret"
  policy      = data.aws_iam_policy_document.slack_secret_access.json
  
  tags = var.tags
}

# Lambda layer for Slack SDK (optional)
resource "aws_lambda_layer_version" "slack_sdk_layer" {
  count = var.create_lambda_layer ? 1 : 0
  
  filename         = data.archive_file.slack_layer_zip[0].output_path
  layer_name       = "${var.integration_name}-slack-sdk"
  description      = "Slack SDK and dependencies for Lambda functions"
  source_code_hash = data.archive_file.slack_layer_zip[0].output_base64sha256
  
  compatible_runtimes = ["python3.11", "python3.10", "python3.9"]
}

# Create Lambda layer zip file
data "archive_file" "slack_layer_zip" {
  count       = var.create_lambda_layer ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/slack_layer.zip"
  
  source {
    content = templatefile("${path.module}/templates/requirements.txt", {
      slack_sdk_version = var.slack_sdk_version
    })
    filename = "python/requirements.txt"
  }
  
  source {
    content = file("${path.module}/templates/slack_client.py")
    filename = "python/slack_client.py"
  }
}

# CloudWatch log group for Slack integration monitoring
resource "aws_cloudwatch_log_group" "slack_integration_logs" {
  count             = var.enable_logging ? 1 : 0
  name              = "/aws/slack-integration/${var.integration_name}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name    = "${var.integration_name}-slack-logs"
    Purpose = "slack-integration-logging"
  })
}

# SNS topic for Slack notifications (optional)
resource "aws_sns_topic" "slack_notifications" {
  count = var.create_sns_topic ? 1 : 0
  name  = "${var.integration_name}-slack-notifications"
  
  tags = merge(var.tags, {
    Name    = "${var.integration_name}-slack-notifications"
    Purpose = "slack-notification-topic"
  })
}

# SNS topic policy
resource "aws_sns_topic_policy" "slack_notifications_policy" {
  count = var.create_sns_topic ? 1 : 0
  arn   = aws_sns_topic.slack_notifications[0].arn
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowLambdaPublish"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.slack_notifications[0].arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }
        }
      }
    ]
  })
}

# Lambda function for Slack message formatting (optional)
resource "aws_lambda_function" "slack_formatter" {
  count = var.create_formatter_function ? 1 : 0
  
  filename         = data.archive_file.slack_formatter_zip[0].output_path
  function_name    = "${var.integration_name}-slack-formatter"
  role            = aws_iam_role.slack_formatter_role[0].arn
  handler         = "index.handler"
  runtime         = "python3.11"
  timeout         = 30
  memory_size     = 256
  
  source_code_hash = data.archive_file.slack_formatter_zip[0].output_base64sha256
  
  environment {
    variables = {
      SLACK_WEBHOOK_SECRET = aws_secretsmanager_secret.slack_webhook.name
      SLACK_CHANNEL       = var.slack_channel
      DEFAULT_USERNAME    = var.default_bot_username
      AWS_REGION         = data.aws_region.current.name
    }
  }
  
  layers = var.create_lambda_layer ? [aws_lambda_layer_version.slack_sdk_layer[0].arn] : []
  
  tags = merge(var.tags, {
    Name    = "${var.integration_name}-slack-formatter"
    Purpose = "slack-message-formatting"
  })
}

# Slack formatter function code
data "archive_file" "slack_formatter_zip" {
  count       = var.create_formatter_function ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/slack_formatter.zip"
  
  source {
    content = templatefile("${path.module}/templates/formatter_function.py", {
      webhook_secret_name = aws_secretsmanager_secret.slack_webhook.name
      default_channel     = var.slack_channel
      default_username    = var.default_bot_username
    })
    filename = "index.py"
  }
}

# IAM role for formatter function
resource "aws_iam_role" "slack_formatter_role" {
  count = var.create_formatter_function ? 1 : 0
  name  = "${var.integration_name}-slack-formatter-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
  
  tags = var.tags
}

# Basic execution policy for formatter function
resource "aws_iam_role_policy_attachment" "slack_formatter_basic_execution" {
  count      = var.create_formatter_function ? 1 : 0
  role       = aws_iam_role.slack_formatter_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Secret access policy for formatter function
resource "aws_iam_role_policy_attachment" "slack_formatter_secret_access" {
  count      = var.create_formatter_function ? 1 : 0
  role       = aws_iam_role.slack_formatter_role[0].name
  policy_arn = aws_iam_policy.slack_secret_access_policy.arn
}

# CloudWatch alarms for monitoring (optional)
resource "aws_cloudwatch_metric_alarm" "slack_integration_errors" {
  count = var.enable_monitoring ? 1 : 0
  
  alarm_name          = "${var.integration_name}-slack-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "High error rate for Slack integration"
  
  dimensions = var.create_formatter_function ? {
    FunctionName = aws_lambda_function.slack_formatter[0].function_name
  } : {}
  
  tags = var.tags
}

# EventBridge rule for scheduled health checks (optional)
resource "aws_cloudwatch_event_rule" "slack_health_check" {
  count = var.enable_health_checks ? 1 : 0
  
  name                = "${var.integration_name}-slack-health-check"
  description         = "Scheduled health check for Slack integration"
  schedule_expression = var.health_check_schedule
  
  tags = var.tags
}

# EventBridge target for health check
resource "aws_cloudwatch_event_target" "slack_health_check_target" {
  count = var.enable_health_checks && var.create_formatter_function ? 1 : 0
  
  rule      = aws_cloudwatch_event_rule.slack_health_check[0].name
  target_id = "SlackHealthCheckTarget"
  arn       = aws_lambda_function.slack_formatter[0].arn
  
  input = jsonencode({
    health_check = true
    message      = "Slack integration health check"
  })
}

# Permission for EventBridge to invoke formatter function
resource "aws_lambda_permission" "allow_eventbridge" {
  count = var.enable_health_checks && var.create_formatter_function ? 1 : 0
  
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.slack_formatter[0].function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.slack_health_check[0].arn
}