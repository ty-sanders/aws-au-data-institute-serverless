# Data Lake with Sample Data Example
# This example shows how to create a data lake and upload sample data

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Configure AWS provider
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}

# Generate sample data first
resource "null_resource" "generate_sample_data" {
  provisioner "local-exec" {
    command = "python ${path.module}/../../../../scripts/generate_sample_data.py --output-dir ${path.module}/sample-data --transactions-per-partition 1000"
  }

  triggers = {
    always_run = timestamp()
  }
}

# Create the data lake with sample data upload
module "data_lake" {
  source = "../../"

  bucket_name        = var.bucket_name
  upload_sample_data = true
  sample_data_path   = "${path.module}/sample-data"
  
  enable_access_logging = true
  
  lifecycle_rules = {
    intelligent_tiering_days = 7
    glacier_transition_days  = 30
    version_expiration_days  = 14
  }
  
  tags = {
    Environment = "workshop"
    Project     = "data-lake-analytics"
    Example     = "with-sample-data"
  }

  depends_on = [null_resource.generate_sample_data]
}

# Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile to use"
  type        = string
  default     = "ros-sandbox"
}

variable "bucket_name" {
  description = "Base name for the data lake bucket"
  type        = string
  default     = "sample-data-workshop-lake"
}

# Outputs
output "bucket_name" {
  description = "Name of the created data lake bucket"
  value       = module.data_lake.bucket_name
}

output "sample_data_keys" {
  description = "S3 keys for uploaded sample data"
  value       = module.data_lake.sample_data_keys
}

output "data_lake_config" {
  description = "Complete data lake configuration"
  value       = module.data_lake.data_lake_config
}

output "lambda_environment_variables" {
  description = "Environment variables for Lambda functions"
  value       = module.data_lake.lambda_environment_variables
}