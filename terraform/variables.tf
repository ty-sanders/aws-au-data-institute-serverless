# Variables for Main Terraform Configuration

# AWS Configuration
variable "aws_region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "ros-sandbox"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "workshop"
  
  validation {
    condition     = contains(["dev", "staging", "prod", "workshop"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod, workshop."
  }
}

variable "project_name" {
  description = "Name of the project"
  type        = string
  default     = "data-lake-analytics"
  
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*[a-z0-9]$", var.project_name))
    error_message = "Project name must be lowercase, start with a letter, and contain only letters, numbers, and hyphens."
  }
}

# Analytics Configuration
variable "analytics_path" {
  description = "Path to analytics functions directory"
  type        = string
  default     = "../analytics"
}

variable "upload_sample_data" {
  description = "Whether to upload sample data to the data lake"
  type        = bool
  default     = true
}

variable "sample_data_path" {
  description = "Path to sample data directory"
  type        = string
  default     = "../data/sample-dataset"
}

# Lambda Configuration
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

# Bedrock Configuration
variable "enable_bedrock_integration" {
  description = "Enable Bedrock AI integration"
  type        = bool
  default     = true
}

variable "bedrock_model_id" {
  description = "Bedrock foundation model ID"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307-v1:0"
  
  validation {
    condition = contains([
      "anthropic.claude-3-haiku-20240307-v1:0",
      "anthropic.claude-3-sonnet-20240229-v1:0",
      "anthropic.claude-3-opus-20240229-v1:0"
    ], var.bedrock_model_id)
    error_message = "Bedrock model must be a supported Claude 3 model."
  }
}

# Slack Configuration
variable "enable_slack_integration" {
  description = "Enable Slack integration"
  type        = bool
  default     = true
}

variable "slack_webhook_url" {
  description = "Slack webhook URL (will be stored in Secrets Manager)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_channel" {
  description = "Slack channel for notifications"
  type        = string
  default     = "#slack-lambda-test"
  
  validation {
    condition     = can(regex("^#[a-zA-Z0-9-_]+$", var.slack_channel))
    error_message = "Slack channel must start with # and contain only alphanumeric characters, hyphens, and underscores."
  }
}

# Monitoring and Logging
variable "enable_monitoring" {
  description = "Enable CloudWatch monitoring and logging"
  type        = bool
  default     = true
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

variable "create_monitoring_dashboard" {
  description = "Create CloudWatch dashboard for monitoring"
  type        = bool
  default     = true
}

# Development Features
variable "enable_function_urls" {
  description = "Enable Lambda function URLs for easy testing"
  type        = bool
  default     = true
}

variable "create_test_functions" {
  description = "Create test Lambda functions for validation"
  type        = bool
  default     = true
}

# Notification Configuration
variable "create_notification_topic" {
  description = "Create SNS topic for workshop notifications"
  type        = bool
  default     = false
}

variable "notification_email" {
  description = "Email address for workshop notifications"
  type        = string
  default     = ""
}

# Advanced Configuration
variable "enable_vpc" {
  description = "Deploy Lambda functions in VPC"
  type        = bool
  default     = false
}

variable "vpc_config" {
  description = "VPC configuration for Lambda functions"
  type = object({
    subnet_ids         = list(string)
    security_group_ids = list(string)
  })
  default = null
}

variable "enable_xray_tracing" {
  description = "Enable AWS X-Ray tracing"
  type        = bool
  default     = false
}

variable "custom_domain" {
  description = "Custom domain configuration for API Gateway"
  type = object({
    domain_name     = string
    certificate_arn = string
    hosted_zone_id  = string
  })
  default = null
}

# Cost Management
variable "enable_cost_alerts" {
  description = "Enable AWS Budgets cost alerts"
  type        = bool
  default     = false
}

variable "monthly_budget_limit" {
  description = "Monthly budget limit in USD"
  type        = number
  default     = 100
}

variable "budget_alert_emails" {
  description = "Email addresses for budget alerts"
  type        = list(string)
  default     = []
}

# Security Configuration
variable "enable_encryption" {
  description = "Enable encryption for all supported resources"
  type        = bool
  default     = true
}

variable "kms_key_id" {
  description = "KMS key ID for encryption (uses AWS managed keys if not specified)"
  type        = string
  default     = null
}

variable "enable_access_logging" {
  description = "Enable access logging for all supported resources"
  type        = bool
  default     = true
}

# Workshop-Specific Configuration
variable "workshop_duration_hours" {
  description = "Expected workshop duration in hours (affects resource lifecycle)"
  type        = number
  default     = 8
}

variable "max_participants" {
  description = "Maximum number of workshop participants"
  type        = number
  default     = 50
}

variable "enable_participant_isolation" {
  description = "Enable resource isolation per participant"
  type        = bool
  default     = false
}

variable "workshop_schedule" {
  description = "Workshop schedule configuration"
  type = object({
    start_time = optional(string, "09:00")
    end_time   = optional(string, "17:00")
    timezone   = optional(string, "UTC")
    days       = optional(list(string), ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday"])
  })
  default = {}
}

# Feature Flags
variable "feature_flags" {
  description = "Feature flags for enabling/disabling specific workshop features"
  type = object({
    enable_advanced_analytics = optional(bool, true)
    enable_real_time_streaming = optional(bool, false)
    enable_ml_integration     = optional(bool, false)
    enable_data_visualization = optional(bool, false)
    enable_api_gateway        = optional(bool, false)
  })
  default = {}
}

# Resource Tagging
variable "additional_tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}