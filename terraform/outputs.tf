# Outputs for Main Terraform Configuration

# Data Lake Outputs
output "data_lake_bucket_name" {
  description = "Name of the S3 data lake bucket"
  value       = module.data_lake.bucket_name
}

output "data_lake_bucket_arn" {
  description = "ARN of the S3 data lake bucket"
  value       = module.data_lake.bucket_arn
}

output "sample_data_keys" {
  description = "S3 keys for uploaded sample data"
  value       = module.data_lake.sample_data_keys
}

# Lambda Factory Outputs
output "lambda_function_names" {
  description = "Map of analytics script names to Lambda function names"
  value       = module.lambda_factory.function_names
}

output "lambda_function_arns" {
  description = "Map of analytics script names to Lambda function ARNs"
  value       = module.lambda_factory.function_arns
}

output "lambda_function_urls" {
  description = "Map of analytics script names to function URLs (if enabled)"
  value       = module.lambda_factory.function_urls
}

output "ecr_repository_urls" {
  description = "Map of analytics script names to ECR repository URLs"
  value       = module.lambda_factory.ecr_repository_urls
}

# Bedrock Agent Outputs (conditional)
output "bedrock_agent_id" {
  description = "ID of the Bedrock agent"
  value       = var.enable_bedrock_integration ? module.bedrock_agent[0].agent_id : null
}

output "bedrock_agent_alias_id" {
  description = "Alias ID of the Bedrock agent"
  value       = var.enable_bedrock_integration ? module.bedrock_agent[0].agent_alias_id : null
}

# Slack Integration Outputs (conditional)
output "slack_webhook_secret_name" {
  description = "Name of the Slack webhook secret in AWS Secrets Manager"
  value       = var.enable_slack_integration ? module.slack_integration[0].webhook_secret_name : null
}

output "slack_formatter_function_name" {
  description = "Name of the Slack formatter Lambda function"
  value       = var.enable_slack_integration ? module.slack_integration[0].formatter_function_name : null
}

# Workshop Configuration Summary
output "workshop_config" {
  description = "Complete workshop configuration summary"
  value = {
    workshop_name     = local.workshop_name
    environment      = var.environment
    aws_region       = var.aws_region
    
    # Data Lake
    data_lake = {
      bucket_name = module.data_lake.bucket_name
      bucket_arn  = module.data_lake.bucket_arn
      s3_paths    = module.data_lake.s3_paths
    }
    
    # Analytics Functions
    analytics = {
      function_count    = module.lambda_factory.function_count
      function_names    = module.lambda_factory.function_names
      python_functions  = module.lambda_factory.python_functions
      r_functions      = module.lambda_factory.r_functions
    }
    
    # AI Integration
    ai_integration = {
      enabled           = var.enable_bedrock_integration
      agent_id         = var.enable_bedrock_integration ? module.bedrock_agent[0].agent_id : null
      foundation_model = var.bedrock_model_id
    }
    
    # Slack Integration
    slack_integration = {
      enabled     = var.enable_slack_integration
      channel     = var.slack_channel
      secret_name = var.enable_slack_integration ? module.slack_integration[0].webhook_secret_name : null
    }
    
    # Monitoring
    monitoring = {
      enabled           = var.enable_monitoring
      dashboard_created = var.create_monitoring_dashboard
      log_retention     = var.log_retention_days
    }
  }
}

# Testing and Development Outputs
output "test_commands" {
  description = "Commands for testing the deployed workshop infrastructure"
  value = {
    # Data generation
    generate_data = "python scripts/generate_sample_data.py --output-dir data/sample-dataset --transactions-per-partition 1000"
    
    # Lambda function testing
    test_lambda_functions = {
      for name, arn in module.lambda_factory.function_arns :
      name => "aws lambda invoke --function-name ${module.lambda_factory.function_names[name]} --payload '{}' response.json --region ${var.aws_region}"
    }
    
    # Bedrock agent testing
    test_bedrock_agent = var.enable_bedrock_integration ? "aws bedrock-agent-runtime invoke-agent --agent-id ${module.bedrock_agent[0].agent_id} --agent-alias-id ${module.bedrock_agent[0].agent_alias_id} --session-id test-session --input-text 'Analyze sample data' --region ${var.aws_region}" : "Bedrock agent not enabled"
    
    # Slack integration testing
    test_slack_integration = var.enable_slack_integration ? "aws lambda invoke --function-name ${module.slack_integration[0].formatter_function_name} --payload '{\"test\": true}' response.json --region ${var.aws_region}" : "Slack integration not enabled"
    
    # S3 data access
    list_sample_data = "aws s3 ls s3://${module.data_lake.bucket_name}/raw/sample-dataset/ --recursive --region ${var.aws_region}"
  }
}

# Monitoring and Observability Outputs
output "monitoring_resources" {
  description = "Monitoring and observability resource information"
  value = {
    cloudwatch_dashboard = var.create_monitoring_dashboard ? "${local.workshop_name}-dashboard" : null
    
    log_groups = {
      lambda_functions = [for name in keys(module.lambda_factory.function_names) : "/aws/lambda/${module.lambda_factory.function_names[name]}"]
      bedrock_agent   = var.enable_bedrock_integration ? module.bedrock_agent[0].log_group_name : null
      slack_integration = var.enable_slack_integration ? module.slack_integration[0].log_group_name : null
    }
    
    metrics_namespaces = [
      "AWS/Lambda",
      "AWS/S3", 
      "AWS/Bedrock/Agent",
      "Custom/SlackIntegration"
    ]
  }
}

# Security and Access Outputs
output "security_config" {
  description = "Security configuration and access information"
  value = {
    iam_roles = {
      lambda_execution_roles = module.lambda_factory.lambda_role_arns
      bedrock_agent_role    = var.enable_bedrock_integration ? module.bedrock_agent[0].agent_role_arn : null
    }
    
    secrets_manager = {
      slack_webhook_secret = var.enable_slack_integration ? module.slack_integration[0].webhook_secret_arn : null
    }
    
    s3_bucket_policies = {
      data_lake_policy = module.data_lake.bucket_policy_id
    }
    
    encryption = {
      enabled = var.enable_encryption
      kms_key = var.kms_key_id
    }
  }
}

# Cost Optimization Information
output "cost_optimization" {
  description = "Cost optimization recommendations and resource usage"
  value = {
    estimated_monthly_cost = {
      lambda_functions = "$10-50 (depending on usage)"
      s3_storage      = "$5-20 (depending on data volume)"
      bedrock_agent   = "$5-100 (depending on usage)"
      cloudwatch_logs = "$2-10 (depending on log volume)"
      secrets_manager = "$0.40 per secret"
    }
    
    cost_optimization_tips = [
      "Monitor Lambda function memory usage and right-size",
      "Set appropriate CloudWatch log retention periods",
      "Use S3 lifecycle policies for cost-effective storage",
      "Monitor Bedrock token usage and optimize prompts",
      "Clean up unused ECR images regularly"
    ]
    
    resource_counts = {
      lambda_functions = module.lambda_factory.function_count
      s3_buckets      = 1
      ecr_repositories = module.lambda_factory.function_count
      secrets         = 1
      iam_roles       = module.lambda_factory.function_count + 1
    }
  }
}

# Workshop Participant Information
output "participant_info" {
  description = "Information for workshop participants"
  value = {
    getting_started = {
      data_lake_bucket = module.data_lake.bucket_name
      sample_data_path = "s3://${module.data_lake.bucket_name}/raw/sample-dataset/"
      slack_channel   = var.slack_channel
    }
    
    function_urls = var.enable_function_urls ? {
      for name, url in module.lambda_factory.function_urls :
      name => url
    } : {}
    
    development_resources = {
      analytics_functions_path = var.analytics_path
      sample_data_generator   = "scripts/generate_sample_data.py"
      documentation_path      = "docs/"
    }
    
    support_resources = {
      cloudwatch_logs = "https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#logsV2:log-groups"
      s3_console     = "https://console.aws.amazon.com/s3/buckets/${module.data_lake.bucket_name}?region=${var.aws_region}"
      lambda_console = "https://console.aws.amazon.com/lambda/home?region=${var.aws_region}#/functions"
    }
  }
}

# Deployment Information
output "deployment_info" {
  description = "Information about the deployment"
  value = {
    deployed_at     = timestamp()
    terraform_version = "1.6.0"
    aws_region      = var.aws_region
    environment     = var.environment
    project_name    = var.project_name
    
    modules_deployed = {
      data_lake         = true
      lambda_factory    = true
      bedrock_agent     = var.enable_bedrock_integration
      slack_integration = var.enable_slack_integration
    }
    
    features_enabled = {
      function_urls     = var.enable_function_urls
      monitoring       = var.enable_monitoring
      sample_data      = var.upload_sample_data
      test_functions   = var.create_test_functions
    }
  }
}