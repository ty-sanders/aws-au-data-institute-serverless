# Outputs for Bedrock Agent Module

output "agent_id" {
  description = "ID of the created Bedrock agent"
  value       = aws_bedrockagent_agent.analytics_agent.agent_id
}

output "agent_arn" {
  description = "ARN of the created Bedrock agent"
  value       = aws_bedrockagent_agent.analytics_agent.agent_arn
}

output "agent_name" {
  description = "Name of the created Bedrock agent"
  value       = aws_bedrockagent_agent.analytics_agent.agent_name
}

output "agent_alias_id" {
  description = "ID of the agent alias"
  value       = aws_bedrockagent_agent_alias.analytics_agent_alias.agent_alias_id
}

output "agent_alias_arn" {
  description = "ARN of the agent alias"
  value       = aws_bedrockagent_agent_alias.analytics_agent_alias.agent_alias_arn
}

output "prepared_alias_id" {
  description = "ID of the prepared agent alias"
  value       = aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_id
}

output "prepared_alias_arn" {
  description = "ARN of the prepared agent alias"
  value       = aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_arn
}

output "agent_role_arn" {
  description = "ARN of the agent execution role"
  value       = aws_iam_role.bedrock_agent_role.arn
}

output "agent_role_name" {
  description = "Name of the agent execution role"
  value       = aws_iam_role.bedrock_agent_role.name
}

output "foundation_model_id" {
  description = "Foundation model ID used by the agent"
  value       = var.foundation_model_id
}

output "artifacts_bucket_name" {
  description = "Name of the artifacts S3 bucket (if created)"
  value       = var.create_artifacts_bucket ? aws_s3_bucket.agent_artifacts[0].bucket : null
}

output "artifacts_bucket_arn" {
  description = "ARN of the artifacts S3 bucket (if created)"
  value       = var.create_artifacts_bucket ? aws_s3_bucket.agent_artifacts[0].arn : null
}

output "log_group_name" {
  description = "Name of the CloudWatch log group (if enabled)"
  value       = var.enable_logging ? aws_cloudwatch_log_group.agent_logs[0].name : null
}

output "log_group_arn" {
  description = "ARN of the CloudWatch log group (if enabled)"
  value       = var.enable_logging ? aws_cloudwatch_log_group.agent_logs[0].arn : null
}

output "test_function_name" {
  description = "Name of the test Lambda function (if created)"
  value       = var.create_test_function ? aws_lambda_function.agent_test_function[0].function_name : null
}

output "test_function_arn" {
  description = "ARN of the test Lambda function (if created)"
  value       = var.create_test_function ? aws_lambda_function.agent_test_function[0].arn : null
}

# Configuration summary for integration with other modules
output "bedrock_agent_config" {
  description = "Bedrock agent configuration summary"
  value = {
    agent_id              = aws_bedrockagent_agent.analytics_agent.agent_id
    agent_arn             = aws_bedrockagent_agent.analytics_agent.agent_arn
    agent_alias_id        = aws_bedrockagent_agent_alias.analytics_agent_alias.agent_alias_id
    prepared_alias_id     = aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_id
    foundation_model_id   = var.foundation_model_id
    agent_role_arn        = aws_iam_role.bedrock_agent_role.arn
    region               = data.aws_region.current.name
    logging_enabled      = var.enable_logging
    artifacts_bucket     = var.create_artifacts_bucket ? aws_s3_bucket.agent_artifacts[0].bucket : null
  }
}

# Environment variables for Lambda functions
output "lambda_environment_variables" {
  description = "Environment variables for Lambda functions to use the agent"
  value = {
    BEDROCK_AGENT_ID       = aws_bedrockagent_agent.analytics_agent.agent_id
    BEDROCK_AGENT_ALIAS_ID = aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_id
    BEDROCK_REGION         = data.aws_region.current.name
    BEDROCK_MODEL_ID       = var.foundation_model_id
  }
}

# Testing information
output "test_commands" {
  description = "Commands for testing the Bedrock agent"
  value = {
    aws_cli_invoke = "aws bedrock-agent-runtime invoke-agent --agent-id ${aws_bedrockagent_agent.analytics_agent.agent_id} --agent-alias-id ${aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_id} --session-id test-session --input-text 'Analyze this sample data' --region ${data.aws_region.current.name}"
    
    lambda_test = var.create_test_function ? "aws lambda invoke --function-name ${aws_lambda_function.agent_test_function[0].function_name} --payload '{\"test_message\": \"Hello agent\"}' response.json" : "Test function not created"
    
    curl_test = var.create_test_function ? "curl -X POST https://lambda-url.${data.aws_region.current.name}.on.aws/ -d '{\"test_message\": \"Hello agent\"}'" : "Function URL not available"
  }
}

# Agent invocation details
output "invocation_details" {
  description = "Details needed to invoke the agent from applications"
  value = {
    service_name    = "bedrock-agent-runtime"
    operation       = "invoke_agent"
    required_params = {
      agentId      = aws_bedrockagent_agent.analytics_agent.agent_id
      agentAliasId = aws_bedrockagent_agent_alias.analytics_agent_prepared.agent_alias_id
      sessionId    = "generated-session-id"
      inputText    = "user-input-text"
    }
    optional_params = {
      enableTrace           = var.enable_trace
      endSession           = false
      sessionState         = {}
      memoryId            = null
      inputFiles          = []
    }
  }
}

# IAM permissions needed for Lambda functions
output "required_lambda_permissions" {
  description = "IAM permissions needed for Lambda functions to invoke the agent"
  value = {
    policy_document = jsonencode({
      Version = "2012-10-17"
      Statement = [
        {
          Effect = "Allow"
          Action = [
            "bedrock:InvokeAgent"
          ]
          Resource = [
            aws_bedrockagent_agent.analytics_agent.agent_arn,
            "${aws_bedrockagent_agent.analytics_agent.agent_arn}/*"
          ]
        }
      ]
    })
    
    managed_policy_arns = []
    
    inline_policies = {
      bedrock_agent_access = {
        effect = "Allow"
        actions = [
          "bedrock:InvokeAgent"
        ]
        resources = [
          aws_bedrockagent_agent.analytics_agent.agent_arn,
          "${aws_bedrockagent_agent.analytics_agent.agent_arn}/*"
        ]
      }
    }
  }
}

# Monitoring and observability outputs
output "monitoring_config" {
  description = "Monitoring configuration for the agent"
  value = {
    cloudwatch_log_group = var.enable_logging ? aws_cloudwatch_log_group.agent_logs[0].name : null
    metrics_namespace    = "AWS/Bedrock/Agent"
    agent_metrics = [
      "InvocationCount",
      "InvocationLatency",
      "InvocationErrors",
      "TokensUsed"
    ]
    recommended_alarms = [
      {
        name        = "HighErrorRate"
        metric      = "InvocationErrors"
        threshold   = 5
        period      = 300
        statistic   = "Sum"
        comparison  = "GreaterThanThreshold"
      },
      {
        name        = "HighLatency"
        metric      = "InvocationLatency"
        threshold   = 30000
        period      = 300
        statistic   = "Average"
        comparison  = "GreaterThanThreshold"
      }
    ]
  }
}

# Cost optimization information
output "cost_optimization" {
  description = "Cost optimization recommendations"
  value = {
    model_cost_per_1k_tokens = {
      "anthropic.claude-3-haiku-20240307-v1:0"  = 0.00025
      "anthropic.claude-3-sonnet-20240229-v1:0" = 0.003
      "anthropic.claude-3-opus-20240229-v1:0"   = 0.015
    }
    
    recommendations = [
      "Use Claude 3 Haiku for cost-effective summarization tasks",
      "Implement session management to reduce redundant processing",
      "Set appropriate idle session TTL to balance cost and user experience",
      "Monitor token usage and optimize prompt templates",
      "Consider batch processing for multiple analytics results"
    ]
    
    estimated_monthly_cost = {
      low_usage    = "$5-20 (1000 invocations/month)"
      medium_usage = "$50-200 (10000 invocations/month)"
      high_usage   = "$500-2000 (100000 invocations/month)"
    }
  }
}