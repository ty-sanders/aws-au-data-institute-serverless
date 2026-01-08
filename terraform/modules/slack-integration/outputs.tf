# Outputs for Slack Integration Module

output "webhook_secret_name" {
  description = "Name of the Slack webhook secret in AWS Secrets Manager"
  value       = aws_secretsmanager_secret.slack_webhook.name
}

output "webhook_secret_arn" {
  description = "ARN of the Slack webhook secret"
  value       = aws_secretsmanager_secret.slack_webhook.arn
}

output "secret_access_policy_arn" {
  description = "ARN of the IAM policy for accessing the Slack webhook secret"
  value       = aws_iam_policy.slack_secret_access_policy.arn
}

output "lambda_layer_arn" {
  description = "ARN of the Slack SDK Lambda layer (if created)"
  value       = var.create_lambda_layer ? aws_lambda_layer_version.slack_sdk_layer[0].arn : null
}

output "lambda_layer_version" {
  description = "Version of the Slack SDK Lambda layer (if created)"
  value       = var.create_lambda_layer ? aws_lambda_layer_version.slack_sdk_layer[0].version : null
}

output "formatter_function_name" {
  description = "Name of the Slack formatter Lambda function (if created)"
  value       = var.create_formatter_function ? aws_lambda_function.slack_formatter[0].function_name : null
}

output "formatter_function_arn" {
  description = "ARN of the Slack formatter Lambda function (if created)"
  value       = var.create_formatter_function ? aws_lambda_function.slack_formatter[0].arn : null
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic for Slack notifications (if created)"
  value       = var.create_sns_topic ? aws_sns_topic.slack_notifications[0].arn : null
}

output "log_group_name" {
  description = "Name of the CloudWatch log group (if enabled)"
  value       = var.enable_logging ? aws_cloudwatch_log_group.slack_integration_logs[0].name : null
}

output "log_group_arn" {
  description = "ARN of the CloudWatch log group (if enabled)"
  value       = var.enable_logging ? aws_cloudwatch_log_group.slack_integration_logs[0].arn : null
}

# Configuration summary for integration with other modules
output "slack_integration_config" {
  description = "Slack integration configuration summary"
  value = {
    webhook_secret_name     = aws_secretsmanager_secret.slack_webhook.name
    webhook_secret_arn      = aws_secretsmanager_secret.slack_webhook.arn
    secret_access_policy_arn = aws_iam_policy.slack_secret_access_policy.arn
    slack_channel          = var.slack_channel
    default_bot_username   = var.default_bot_username
    lambda_layer_arn       = var.create_lambda_layer ? aws_lambda_layer_version.slack_sdk_layer[0].arn : null
    formatter_function_arn = var.create_formatter_function ? aws_lambda_function.slack_formatter[0].arn : null
    region                = data.aws_region.current.name
    integration_name      = var.integration_name
  }
}

# Environment variables for Lambda functions
output "lambda_environment_variables" {
  description = "Environment variables for Lambda functions to use Slack integration"
  value = {
    SLACK_WEBHOOK_SECRET = aws_secretsmanager_secret.slack_webhook.name
    SLACK_CHANNEL       = var.slack_channel
    SLACK_BOT_USERNAME  = var.default_bot_username
    SLACK_REGION        = data.aws_region.current.name
  }
}

# IAM permissions needed for Lambda functions
output "required_lambda_permissions" {
  description = "IAM permissions needed for Lambda functions to use Slack integration"
  value = {
    policy_arns = [
      aws_iam_policy.slack_secret_access_policy.arn
    ]
    
    inline_policies = {
      slack_secret_access = {
        effect = "Allow"
        actions = [
          "secretsmanager:GetSecretValue"
        ]
        resources = [
          aws_secretsmanager_secret.slack_webhook.arn
        ]
      }
    }
    
    lambda_layers = var.create_lambda_layer ? [
      aws_lambda_layer_version.slack_sdk_layer[0].arn
    ] : []
  }
}

# Testing and validation outputs
output "test_commands" {
  description = "Commands for testing the Slack integration"
  value = {
    test_secret_access = "aws secretsmanager get-secret-value --secret-id ${aws_secretsmanager_secret.slack_webhook.name} --region ${data.aws_region.current.name}"
    
    test_formatter_function = var.create_formatter_function ? "aws lambda invoke --function-name ${aws_lambda_function.slack_formatter[0].function_name} --payload '{\"test\": true, \"message\": \"Test notification\"}' response.json" : "Formatter function not created"
    
    curl_webhook_test = "curl -X POST WEBHOOK_URL -H 'Content-type: application/json' --data '{\"text\":\"Test message from workshop\"}'"
  }
}

# Monitoring and observability outputs
output "monitoring_config" {
  description = "Monitoring configuration for Slack integration"
  value = {
    cloudwatch_log_group = var.enable_logging ? aws_cloudwatch_log_group.slack_integration_logs[0].name : null
    
    metrics_namespace = "Custom/SlackIntegration"
    
    recommended_metrics = [
      "MessagesSent",
      "MessagesFailure", 
      "WebhookLatency",
      "SecretAccessCount"
    ]
    
    alarm_arn = var.enable_monitoring ? aws_cloudwatch_metric_alarm.slack_integration_errors[0].arn : null
    
    health_check_schedule = var.enable_health_checks ? var.health_check_schedule : null
  }
}

# Security and compliance outputs
output "security_config" {
  description = "Security configuration for Slack integration"
  value = {
    secret_encryption = "AES-256 (AWS managed)"
    secret_recovery_window = var.secret_recovery_window
    iam_policy_arn = aws_iam_policy.slack_secret_access_policy.arn
    
    security_recommendations = [
      "Rotate webhook URLs regularly",
      "Monitor secret access patterns",
      "Use least-privilege IAM policies",
      "Enable CloudTrail for audit logging",
      "Implement webhook signature validation"
    ]
    
    compliance_features = {
      encryption_at_rest = true
      encryption_in_transit = true
      access_logging = var.enable_logging
      secret_rotation = var.security_settings.enable_secret_rotation
    }
  }
}

# Integration examples and templates
output "integration_examples" {
  description = "Code examples for integrating with Slack"
  value = {
    python_example = <<-EOT
      import boto3
      import json
      import requests
      
      def send_slack_notification(message, channel="${var.slack_channel}"):
          # Get webhook URL from Secrets Manager
          secrets_client = boto3.client('secretsmanager')
          response = secrets_client.get_secret_value(
              SecretId='${aws_secretsmanager_secret.slack_webhook.name}'
          )
          webhook_url = response['SecretString']
          
          # Send message to Slack
          payload = {
              'channel': channel,
              'username': '${var.default_bot_username}',
              'text': message
          }
          
          response = requests.post(webhook_url, json=payload)
          return response.status_code == 200
    EOT
    
    terraform_usage = <<-EOT
      module "slack_integration" {
        source = "./modules/slack-integration"
        
        integration_name    = "my-analytics-slack"
        webhook_secret_name = "my-app/slack-webhook"
        slack_channel      = "#analytics-results"
        
        create_lambda_layer      = true
        create_formatter_function = true
        enable_monitoring       = true
        
        tags = {
          Environment = "production"
          Project     = "analytics"
        }
      }
    EOT
  }
}

# Cost optimization information
output "cost_optimization" {
  description = "Cost optimization recommendations"
  value = {
    estimated_monthly_costs = {
      secrets_manager = "$0.40 per secret per month"
      lambda_layer    = "No additional cost"
      cloudwatch_logs = "$0.50 per GB ingested"
      lambda_invocations = "$0.20 per 1M requests"
    }
    
    cost_optimization_tips = [
      "Use single webhook secret for multiple channels",
      "Implement message batching to reduce Lambda invocations",
      "Set appropriate log retention periods",
      "Monitor and optimize message frequency",
      "Use SNS for fan-out to reduce direct Lambda calls"
    ]
    
    resource_usage = {
      secrets_manager_secrets = 1
      lambda_functions = var.create_formatter_function ? 1 : 0
      lambda_layers = var.create_lambda_layer ? 1 : 0
      cloudwatch_log_groups = var.enable_logging ? 1 : 0
      sns_topics = var.create_sns_topic ? 1 : 0
    }
  }
}