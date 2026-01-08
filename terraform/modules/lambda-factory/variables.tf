# Variables for Lambda Factory Module

variable "analytics_path" {
  description = "Path to the analytics directory containing R and Python scripts"
  type        = string
  default     = "../analytics"
}

variable "function_name_prefix" {
  description = "Prefix for Lambda function names"
  type        = string
  default     = "workshop"
  
  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]*$", var.function_name_prefix))
    error_message = "Function name prefix must start with a letter and contain only alphanumeric characters and hyphens."
  }
}

variable "data_lake_config" {
  description = "Data lake configuration from the data-lake module"
  type = object({
    bucket_name                = string
    bucket_arn                 = string
    raw_data_prefix           = string
    processed_data_prefix     = string
    temp_data_prefix          = string
    lambda_environment_variables = map(string)
  })
}

variable "aws_profile" {
  description = "AWS CLI profile to use for Docker operations"
  type        = string
  default     = "ros-sandbox"
}

variable "lambda_memory_size" {
  description = "Memory size for Lambda functions in MB"
  type        = number
  default     = 1024
  
  validation {
    condition     = var.lambda_memory_size >= 128 && var.lambda_memory_size <= 10240
    error_message = "Lambda memory size must be between 128 MB and 10,240 MB."
  }
}

variable "lambda_timeout" {
  description = "Timeout for Lambda functions in seconds"
  type        = number
  default     = 300
  
  validation {
    condition     = var.lambda_timeout >= 1 && var.lambda_timeout <= 900
    error_message = "Lambda timeout must be between 1 and 900 seconds."
  }
}

variable "log_retention_days" {
  description = "CloudWatch log retention period in days"
  type        = number
  default     = 14
  
  validation {
    condition = contains([
      1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653
    ], var.log_retention_days)
    error_message = "Log retention days must be a valid CloudWatch retention period."
  }
}

variable "log_level" {
  description = "Log level for Lambda functions"
  type        = string
  default     = "INFO"
  
  validation {
    condition     = contains(["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"], var.log_level)
    error_message = "Log level must be one of: DEBUG, INFO, WARNING, ERROR, CRITICAL."
  }
}

variable "enable_bedrock_integration" {
  description = "Enable Bedrock AI integration for result summarization"
  type        = bool
  default     = true
}

variable "bedrock_agent_id" {
  description = "Bedrock agent ID for AI summarization"
  type        = string
  default     = ""
}

variable "enable_slack_integration" {
  description = "Enable Slack integration for result sharing"
  type        = bool
  default     = true
}

variable "slack_webhook_secret_name" {
  description = "AWS Secrets Manager secret name for Slack webhook URL"
  type        = string
  default     = "workshop/slack-webhook-url"
}

variable "enable_function_urls" {
  description = "Enable Lambda function URLs for easy testing"
  type        = bool
  default     = true
}

variable "enable_monitoring" {
  description = "Enable CloudWatch monitoring and alarms"
  type        = bool
  default     = true
}

variable "additional_environment_variables" {
  description = "Additional environment variables to set in Lambda functions"
  type        = map(string)
  default     = {}
}

variable "container_build_timeout" {
  description = "Timeout for container build operations in minutes"
  type        = number
  default     = 10
}

variable "ecr_image_tag_mutability" {
  description = "Image tag mutability setting for ECR repositories"
  type        = string
  default     = "MUTABLE"
  
  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.ecr_image_tag_mutability)
    error_message = "ECR image tag mutability must be either MUTABLE or IMMUTABLE."
  }
}

variable "ecr_scan_on_push" {
  description = "Enable vulnerability scanning on image push to ECR"
  type        = bool
  default     = true
}

variable "lambda_architecture" {
  description = "Instruction set architecture for Lambda functions"
  type        = string
  default     = "x86_64"
  
  validation {
    condition     = contains(["x86_64", "arm64"], var.lambda_architecture)
    error_message = "Lambda architecture must be either x86_64 or arm64."
  }
}

variable "lambda_reserved_concurrency" {
  description = "Reserved concurrency for Lambda functions (null for unreserved)"
  type        = number
  default     = null
}

variable "lambda_provisioned_concurrency" {
  description = "Provisioned concurrency for Lambda functions"
  type        = number
  default     = null
}

variable "enable_xray_tracing" {
  description = "Enable AWS X-Ray tracing for Lambda functions"
  type        = bool
  default     = false
}

variable "lambda_layers" {
  description = "List of Lambda layer ARNs to attach to functions"
  type        = list(string)
  default     = []
}

variable "vpc_config" {
  description = "VPC configuration for Lambda functions"
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  default = null
}

variable "dead_letter_config" {
  description = "Dead letter queue configuration for Lambda functions"
  type = object({
    target_arn = string
  })
  default = null
}

variable "file_system_config" {
  description = "EFS file system configuration for Lambda functions"
  type = object({
    arn              = string
    local_mount_path = string
  })
  default = null
}

variable "image_config" {
  description = "Container image configuration for Lambda functions"
  type = object({
    entry_point       = list(string)
    command          = list(string)
    working_directory = string
  })
  default = null
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "data-lake-analytics-workshop"
    Component   = "lambda-factory"
    ManagedBy   = "terraform"
  }
}

# Performance optimization variables
variable "enable_reserved_concurrency" {
  description = "Enable reserved concurrency for predictable performance"
  type        = bool
  default     = false
}

variable "reserved_concurrency_limit" {
  description = "Reserved concurrency limit per function"
  type        = number
  default     = 10
  
  validation {
    condition     = var.reserved_concurrency_limit >= 0 && var.reserved_concurrency_limit <= 1000
    error_message = "Reserved concurrency limit must be between 0 and 1000."
  }
}

variable "enable_provisioned_concurrency" {
  description = "Enable provisioned concurrency for ultra-low latency"
  type        = bool
  default     = false
}

variable "provisioned_concurrency_count" {
  description = "Number of provisioned concurrent executions"
  type        = number
  default     = 5
  
  validation {
    condition     = var.provisioned_concurrency_count >= 1 && var.provisioned_concurrency_count <= 1000
    error_message = "Provisioned concurrency count must be between 1 and 1000."
  }
}

variable "cold_start_threshold_ms" {
  description = "Cold start threshold in milliseconds for monitoring"
  type        = number
  default     = 5000
  
  validation {
    condition     = var.cold_start_threshold_ms >= 1000 && var.cold_start_threshold_ms <= 30000
    error_message = "Cold start threshold must be between 1000 and 30000 milliseconds."
  }
}

variable "enable_container_caching" {
  description = "Enable Docker layer caching for faster builds"
  type        = bool
  default     = true
}

variable "container_cache_ttl_hours" {
  description = "Container cache TTL in hours"
  type        = number
  default     = 24
  
  validation {
    condition     = var.container_cache_ttl_hours >= 1 && var.container_cache_ttl_hours <= 168
    error_message = "Container cache TTL must be between 1 and 168 hours (1 week)."
  }
}

variable "enable_performance_dashboard" {
  description = "Enable CloudWatch performance dashboard"
  type        = bool
  default     = true
}

variable "performance_alert_email" {
  description = "Email address for performance alerts (optional)"
  type        = string
  default     = ""
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "custom_runtime_configs" {
  description = "Custom runtime-specific configurations"
  type = map(object({
    memory_size    = optional(number)
    timeout        = optional(number)
    environment    = optional(map(string), {})
    layers         = optional(list(string), [])
  }))
  default = {}
}

variable "function_specific_configs" {
  description = "Function-specific configurations (overrides runtime configs)"
  type = map(object({
    memory_size    = optional(number)
    timeout        = optional(number)
    environment    = optional(map(string), {})
    layers         = optional(list(string), [])
    reserved_concurrency = optional(number)
  }))
  default = {}
}