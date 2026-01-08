# Outputs for Lambda Factory Module

output "function_names" {
  description = "Map of script names to Lambda function names"
  value = {
    for key, config in local.all_functions : key => config.function_name
  }
}

output "function_arns" {
  description = "Map of script names to Lambda function ARNs"
  value = {
    for key, func in aws_lambda_function.analytics_functions : key => func.arn
  }
}

output "function_invoke_arns" {
  description = "Map of script names to Lambda function invoke ARNs"
  value = {
    for key, func in aws_lambda_function.analytics_functions : key => func.invoke_arn
  }
}

output "function_urls" {
  description = "Map of script names to Lambda function URLs (if enabled)"
  value = var.enable_function_urls ? {
    for key, url in aws_lambda_function_url.function_urls : key => url.function_url
  } : {}
}

output "lambda_role_arns" {
  description = "List of Lambda execution role ARNs"
  value = [
    for role in aws_iam_role.lambda_execution_role : role.arn
  ]
}

output "lambda_role_names" {
  description = "Map of script names to Lambda execution role names"
  value = {
    for key, role in aws_iam_role.lambda_execution_role : key => role.name
  }
}

output "ecr_repository_urls" {
  description = "Map of script names to ECR repository URLs"
  value = {
    for key, repo in aws_ecr_repository.function_repos : key => repo.repository_url
  }
}

output "ecr_repository_arns" {
  description = "Map of script names to ECR repository ARNs"
  value = {
    for key, repo in aws_ecr_repository.function_repos : key => repo.arn
  }
}

output "cloudwatch_log_group_names" {
  description = "Map of script names to CloudWatch log group names"
  value = {
    for key, log_group in aws_cloudwatch_log_group.lambda_logs : key => log_group.name
  }
}

output "cloudwatch_log_group_arns" {
  description = "Map of script names to CloudWatch log group ARNs"
  value = {
    for key, log_group in aws_cloudwatch_log_group.lambda_logs : key => log_group.arn
  }
}

output "discovered_functions" {
  description = "Details of all discovered analytics functions"
  value = local.all_functions
}

output "r_functions" {
  description = "List of discovered R function names"
  value = [
    for key, config in local.all_functions : config.function_name
    if config.runtime == "r"
  ]
}

output "python_functions" {
  description = "List of discovered Python function names"
  value = [
    for key, config in local.all_functions : config.function_name
    if config.runtime == "python"
  ]
}

output "function_count" {
  description = "Total number of created Lambda functions"
  value = length(local.all_functions)
}

output "function_count_by_runtime" {
  description = "Count of functions by runtime"
  value = {
    r      = length([for config in local.all_functions : config if config.runtime == "r"])
    python = length([for config in local.all_functions : config if config.runtime == "python"])
  }
}

# CloudWatch monitoring outputs
output "cloudwatch_alarm_names" {
  description = "Map of CloudWatch alarm names (if monitoring enabled)"
  value = var.enable_monitoring ? {
    error_rate_alarms = {
      for key, alarm in aws_cloudwatch_metric_alarm.lambda_error_rate : key => alarm.alarm_name
    }
    duration_alarms = {
      for key, alarm in aws_cloudwatch_metric_alarm.lambda_duration : key => alarm.alarm_name
    }
    cold_start_alarms = {
      for key, alarm in aws_cloudwatch_metric_alarm.lambda_cold_starts : key => alarm.alarm_name
    }
  } : {}
}

# Performance monitoring outputs
output "performance_monitoring" {
  description = "Performance monitoring configuration and resources"
  value = var.enable_monitoring ? {
    dashboard_name = var.enable_performance_dashboard ? aws_cloudwatch_dashboard.lambda_performance[0].dashboard_name : null
    dashboard_url = var.enable_performance_dashboard ? "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.lambda_performance[0].dashboard_name}" : null
    memory_utilization_metrics = {
      for key, filter in aws_cloudwatch_log_metric_filter.memory_utilization : key => {
        metric_name = "MemoryUtilization"
        namespace = "Lambda/Performance"
        log_group = filter.log_group_name
      }
    }
    dlq_arns = {
      for key, queue in aws_sqs_queue.lambda_dlq : key => queue.arn
    }
    performance_optimizations = {
      reserved_concurrency_enabled = var.enable_reserved_concurrency
      provisioned_concurrency_enabled = var.enable_provisioned_concurrency
      container_caching_enabled = var.enable_container_caching
      cold_start_threshold_ms = var.cold_start_threshold_ms
    }
  } : null
}

# Configuration summary for other modules
output "lambda_factory_config" {
  description = "Lambda Factory configuration summary"
  value = {
    function_name_prefix     = var.function_name_prefix
    analytics_path          = var.analytics_path
    lambda_memory_size      = var.lambda_memory_size
    lambda_timeout          = var.lambda_timeout
    log_retention_days      = var.log_retention_days
    bedrock_integration     = var.enable_bedrock_integration
    slack_integration       = var.enable_slack_integration
    function_urls_enabled   = var.enable_function_urls
    monitoring_enabled      = var.enable_monitoring
    total_functions         = length(local.all_functions)
    runtimes_supported      = ["r", "python"]
  }
}

# Environment variables for external systems
output "lambda_environment_summary" {
  description = "Summary of Lambda environment configuration"
  value = {
    common_variables = merge(
      var.data_lake_config.lambda_environment_variables,
      {
        BEDROCK_AGENT_ID     = var.bedrock_agent_id
        SLACK_WEBHOOK_SECRET = var.slack_webhook_secret_name
        LOG_LEVEL           = var.log_level
      }
    )
    runtime_specific = {
      r = {
        RUNTIME = "r"
        HANDLER = "handler"
      }
      python = {
        RUNTIME = "python"
        HANDLER = "handler.main"
      }
    }
  }
}

# Testing and development outputs
output "test_commands" {
  description = "Commands for testing Lambda functions"
  value = {
    for key, func in aws_lambda_function.analytics_functions : key => {
      aws_cli_invoke = "aws lambda invoke --function-name ${func.function_name} --payload '{}' response.json --profile ${var.aws_profile}"
      curl_invoke = var.enable_function_urls ? "curl -X POST ${aws_lambda_function_url.function_urls[key].function_url}" : "Function URL not enabled"
      log_tail = "aws logs tail ${aws_cloudwatch_log_group.lambda_logs[key].name} --follow --profile ${var.aws_profile}"
    }
  }
}

# Resource ARNs for IAM policies
output "resource_arns" {
  description = "ARNs of created resources for IAM policy references"
  value = {
    lambda_functions = [for func in aws_lambda_function.analytics_functions : func.arn]
    execution_roles  = [for role in aws_iam_role.lambda_execution_role : role.arn]
    ecr_repositories = [for repo in aws_ecr_repository.function_repos : repo.arn]
    log_groups      = [for lg in aws_cloudwatch_log_group.lambda_logs : lg.arn]
  }
}

# Deployment information
output "deployment_info" {
  description = "Information about the Lambda Factory deployment"
  value = {
    deployed_at = timestamp()
    aws_region  = data.aws_region.current.name
    aws_account = data.aws_caller_identity.current.account_id
    terraform_workspace = terraform.workspace
    functions_deployed = length(local.all_functions)
    ecr_repositories_created = length(aws_ecr_repository.function_repos)
    iam_roles_created = length(aws_iam_role.lambda_execution_role)
  }
}