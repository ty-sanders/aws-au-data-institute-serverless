# Variables for Data Lake Module

variable "bucket_name" {
  description = "Base name for the S3 data lake bucket (will have random suffix appended)"
  type        = string
  default     = "workshop-data-lake"

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*[a-z0-9]$", var.bucket_name))
    error_message = "Bucket name must be lowercase, start and end with alphanumeric characters, and contain only hyphens as special characters."
  }
}

variable "lambda_role_arns" {
  description = "List of Lambda execution role ARNs that need access to the data lake"
  type        = list(string)
  default     = []
}

variable "enable_access_logging" {
  description = "Enable CloudWatch logging for S3 access"
  type        = bool
  default     = false
}

variable "enable_lambda_triggers" {
  description = "Enable S3 event notifications to trigger Lambda functions"
  type        = bool
  default     = false
}

variable "lambda_trigger_configs" {
  description = "Configuration for Lambda function triggers from S3 events"
  type = list(object({
    function_arn  = string
    events        = list(string)
    filter_prefix = optional(string, "")
    filter_suffix = optional(string, "")
  }))
  default = []
}

variable "upload_sample_data" {
  description = "Whether to upload sample data to the data lake during deployment"
  type        = bool
  default     = false
}

variable "sample_data_path" {
  description = "Local path to sample data directory (used when upload_sample_data is true)"
  type        = string
  default     = ""
}

variable "lifecycle_rules" {
  description = "Custom lifecycle rules for the S3 bucket"
  type = object({
    intelligent_tiering_days = optional(number, 30)
    glacier_transition_days  = optional(number, 90)
    version_expiration_days  = optional(number, 30)
    temp_data_expiration_days = optional(number, 7)
  })
  default = {}
}

variable "encryption_configuration" {
  description = "S3 bucket encryption configuration"
  type = object({
    sse_algorithm = optional(string, "AES256")
    kms_key_id    = optional(string, "")
  })
  default = {}
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project     = "data-lake-analytics-workshop"
    Environment = "workshop"
    ManagedBy   = "terraform"
  }
}

variable "enable_versioning" {
  description = "Enable S3 bucket versioning"
  type        = bool
  default     = true
}

variable "enable_public_access_block" {
  description = "Enable S3 public access block (recommended for security)"
  type        = bool
  default     = true
}

variable "cors_configuration" {
  description = "CORS configuration for the S3 bucket (if needed for web access)"
  type = object({
    allowed_headers = optional(list(string), [])
    allowed_methods = optional(list(string), ["GET"])
    allowed_origins = optional(list(string), [])
    expose_headers  = optional(list(string), [])
    max_age_seconds = optional(number, 3000)
  })
  default = null
}

variable "notification_configuration" {
  description = "S3 bucket notification configuration"
  type = object({
    cloudwatch_configuration = optional(object({
      events = list(string)
      filter_prefix = optional(string, "")
      filter_suffix = optional(string, "")
    }), null)
    sns_configuration = optional(object({
      topic_arn = string
      events = list(string)
      filter_prefix = optional(string, "")
      filter_suffix = optional(string, "")
    }), null)
  })
  default = {}
}

variable "bucket_policy_statements" {
  description = "Additional IAM policy statements to add to the bucket policy"
  type = list(object({
    sid       = string
    effect    = string
    principals = object({
      type        = string
      identifiers = list(string)
    })
    actions   = list(string)
    resources = list(string)
    conditions = optional(list(object({
      test     = string
      variable = string
      values   = list(string)
    })), [])
  }))
  default = []
}