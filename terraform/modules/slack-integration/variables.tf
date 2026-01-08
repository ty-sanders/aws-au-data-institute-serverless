# Variables for Slack Integration Module

variable "integration_name" {
  description = "Name for the Slack integration resources"
  type        = string
  default     = "workshop-slack"
  
  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]*$", var.integration_name))
    error_message = "Integration name must start with a letter and contain only alphanumeric characters and hyphens."
  }
}

variable "webhook_secret_name" {
  description = "Name of the AWS Secrets Manager secret for Slack webhook URL"
  type        = string
  default     = "workshop/slack-webhook-url"
}

variable "webhook_url" {
  description = "Slack webhook URL (if provided, will be stored in Secrets Manager)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "slack_channel" {
  description = "Default Slack channel for notifications"
  type        = string
  default     = "#slack-lambda-test"
  
  validation {
    condition     = can(regex("^#[a-zA-Z0-9-_]+$", var.slack_channel))
    error_message = "Slack channel must start with # and contain only alphanumeric characters, hyphens, and underscores."
  }
}

variable "default_bot_username" {
  description = "Default username for the Slack bot"
  type        = string
  default     = "Analytics Bot"
}

variable "secret_recovery_window" {
  description = "Recovery window for deleted secrets (in days)"
  type        = number
  default     = 7
  
  validation {
    condition     = var.secret_recovery_window >= 7 && var.secret_recovery_window <= 30
    error_message = "Secret recovery window must be between 7 and 30 days."
  }
}

variable "create_lambda_layer" {
  description = "Create Lambda layer with Slack SDK"
  type        = bool
  default     = true
}

variable "slack_sdk_version" {
  description = "Version of Slack SDK to include in Lambda layer"
  type        = string
  default     = "3.26.0"
}

variable "create_formatter_function" {
  description = "Create Lambda function for message formatting"
  type        = bool
  default     = true
}

variable "create_sns_topic" {
  description = "Create SNS topic for Slack notifications"
  type        = bool
  default     = false
}

variable "enable_logging" {
  description = "Enable CloudWatch logging for Slack integration"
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

variable "enable_monitoring" {
  description = "Enable CloudWatch monitoring and alarms"
  type        = bool
  default     = true
}

variable "enable_health_checks" {
  description = "Enable scheduled health checks for Slack integration"
  type        = bool
  default     = false
}

variable "health_check_schedule" {
  description = "Schedule expression for health checks (EventBridge format)"
  type        = string
  default     = "rate(1 hour)"
}

variable "message_templates" {
  description = "Custom message templates for different notification types"
  type = map(object({
    title_template = string
    body_template  = string
    color         = optional(string, "good")
    emoji         = optional(string, ":chart_with_upwards_trend:")
  }))
  default = {}
}

variable "notification_settings" {
  description = "Notification settings and preferences"
  type = object({
    enable_mentions     = optional(bool, false)
    mention_users      = optional(list(string), [])
    mention_channels   = optional(list(string), [])
    enable_threading   = optional(bool, false)
    max_message_length = optional(number, 4000)
    truncate_long_messages = optional(bool, true)
  })
  default = {}
}

variable "retry_configuration" {
  description = "Retry configuration for failed Slack notifications"
  type = object({
    max_retries     = optional(number, 3)
    retry_delay_ms  = optional(number, 1000)
    backoff_multiplier = optional(number, 2)
    max_delay_ms    = optional(number, 30000)
  })
  default = {}
}

variable "rate_limiting" {
  description = "Rate limiting configuration for Slack API calls"
  type = object({
    requests_per_minute = optional(number, 60)
    burst_limit        = optional(number, 10)
    enable_throttling  = optional(bool, true)
  })
  default = {}
}

variable "security_settings" {
  description = "Security settings for Slack integration"
  type = object({
    encrypt_secrets           = optional(bool, true)
    enable_secret_rotation   = optional(bool, false)
    rotation_schedule        = optional(string, "rate(90 days)")
    allowed_source_ips       = optional(list(string), [])
    enable_webhook_validation = optional(bool, true)
  })
  default = {}
}

variable "integration_features" {
  description = "Feature flags for Slack integration capabilities"
  type = object({
    enable_rich_formatting    = optional(bool, true)
    enable_interactive_buttons = optional(bool, false)
    enable_file_uploads       = optional(bool, false)
    enable_thread_replies     = optional(bool, false)
    enable_emoji_reactions    = optional(bool, true)
    enable_message_updates    = optional(bool, false)
  })
  default = {}
}

variable "custom_fields" {
  description = "Custom fields to include in Slack messages"
  type = list(object({
    name  = string
    value = string
    short = optional(bool, true)
  }))
  default = []
}

variable "webhook_timeout" {
  description = "Timeout for Slack webhook requests (in seconds)"
  type        = number
  default     = 30
  
  validation {
    condition     = var.webhook_timeout >= 5 && var.webhook_timeout <= 300
    error_message = "Webhook timeout must be between 5 and 300 seconds."
  }
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "data-lake-analytics-workshop"
    Component   = "slack-integration"
    ManagedBy   = "terraform"
  }
}

variable "lambda_function_config" {
  description = "Configuration for Lambda functions"
  type = object({
    memory_size = optional(number, 256)
    timeout     = optional(number, 30)
    runtime     = optional(string, "python3.11")
    architecture = optional(string, "x86_64")
  })
  default = {}
}

variable "cloudwatch_dashboard" {
  description = "CloudWatch dashboard configuration"
  type = object({
    create_dashboard = optional(bool, false)
    dashboard_name   = optional(string, "slack-integration")
    widget_config    = optional(map(any), {})
  })
  default = {}
}