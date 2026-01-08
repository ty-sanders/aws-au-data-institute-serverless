# Variables for Bedrock Agent Module

variable "agent_name" {
  description = "Name of the Bedrock agent"
  type        = string
  default     = "analytics-summarizer"
  
  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9]$", var.agent_name))
    error_message = "Agent name must contain only alphanumeric characters and hyphens, and cannot start or end with a hyphen."
  }
}

variable "agent_description" {
  description = "Description of the Bedrock agent"
  type        = string
  default     = "AI agent for analyzing and summarizing analytics function results"
}

variable "agent_alias_name" {
  description = "Name of the agent alias"
  type        = string
  default     = "PROD"
}

variable "foundation_model_id" {
  description = "Foundation model ID for the Bedrock agent"
  type        = string
  default     = "anthropic.claude-3-haiku-20240307-v1:0"
  
  validation {
    condition = contains([
      "anthropic.claude-3-haiku-20240307-v1:0",
      "anthropic.claude-3-sonnet-20240229-v1:0",
      "anthropic.claude-3-opus-20240229-v1:0",
      "anthropic.claude-v2:1",
      "anthropic.claude-v2",
      "anthropic.claude-instant-v1"
    ], var.foundation_model_id)
    error_message = "Foundation model must be a supported Anthropic Claude model."
  }
}

variable "custom_instruction" {
  description = "Custom instruction for the agent (if empty, uses default template)"
  type        = string
  default     = ""
}

variable "idle_session_ttl" {
  description = "Idle session TTL in seconds"
  type        = number
  default     = 3600
  
  validation {
    condition     = var.idle_session_ttl >= 60 && var.idle_session_ttl <= 3600
    error_message = "Idle session TTL must be between 60 and 3600 seconds."
  }
}

variable "enable_prompt_override" {
  description = "Enable custom prompt override configuration"
  type        = bool
  default     = false
}

variable "preprocessing_prompt_template" {
  description = "Custom preprocessing prompt template"
  type        = string
  default     = ""
}

variable "orchestration_prompt_template" {
  description = "Custom orchestration prompt template"
  type        = string
  default     = ""
}

variable "inference_config" {
  description = "Inference configuration for the agent"
  type = object({
    temperature     = optional(number, 0.7)
    top_p          = optional(number, 0.9)
    top_k          = optional(number, 250)
    max_tokens     = optional(number, 2048)
    stop_sequences = optional(list(string), [])
  })
  default = {}
}

variable "create_artifacts_bucket" {
  description = "Create S3 bucket for agent artifacts"
  type        = bool
  default     = false
}

variable "enable_logging" {
  description = "Enable CloudWatch logging for the agent"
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

variable "create_test_function" {
  description = "Create a Lambda function for testing the agent"
  type        = bool
  default     = true
}

variable "agent_permissions" {
  description = "Additional permissions for the agent"
  type = object({
    s3_buckets     = optional(list(string), [])
    lambda_functions = optional(list(string), [])
    additional_policies = optional(list(string), [])
  })
  default = {}
}

variable "knowledge_bases" {
  description = "Knowledge bases to associate with the agent"
  type = list(object({
    knowledge_base_id    = string
    knowledge_base_state = optional(string, "ENABLED")
    description         = optional(string, "")
  }))
  default = []
}

variable "action_groups" {
  description = "Action groups to associate with the agent"
  type = list(object({
    action_group_name        = string
    description             = optional(string, "")
    action_group_state      = optional(string, "ENABLED")
    action_group_executor   = optional(string, "")
    api_schema             = optional(string, "")
    function_schema        = optional(string, "")
  }))
  default = []
}

variable "guardrail_configuration" {
  description = "Guardrail configuration for the agent"
  type = object({
    guardrail_identifier = string
    guardrail_version   = optional(string, "DRAFT")
  })
  default = null
}

variable "customer_encryption_key_arn" {
  description = "ARN of customer-managed KMS key for encryption"
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "data-lake-analytics-workshop"
    Component   = "bedrock-agent"
    ManagedBy   = "terraform"
  }
}

variable "agent_resource_role_arn" {
  description = "Existing IAM role ARN for the agent (if not provided, creates new role)"
  type        = string
  default     = null
}

variable "enable_trace" {
  description = "Enable trace for agent invocations"
  type        = bool
  default     = false
}

variable "memory_configuration" {
  description = "Memory configuration for the agent"
  type = object({
    enabled_memory_types = optional(list(string), ["SESSION_SUMMARY"])
    storage_days        = optional(number, 30)
  })
  default = null
}

variable "agent_collaboration" {
  description = "Agent collaboration configuration"
  type = object({
    collaboration_role_arn = string
    instruction           = optional(string, "")
  })
  default = null
}