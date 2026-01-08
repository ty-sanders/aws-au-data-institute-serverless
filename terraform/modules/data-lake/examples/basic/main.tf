# Basic Data Lake Example
# This example shows the minimal configuration needed to create a data lake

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

# Create the data lake
module "data_lake" {
  source = "../../"

  bucket_name = var.bucket_name
  
  tags = {
    Environment = "workshop"
    Project     = "data-lake-analytics"
    Example     = "basic"
  }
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
  default     = "basic-workshop-data-lake"
}

# Outputs
output "bucket_name" {
  description = "Name of the created data lake bucket"
  value       = module.data_lake.bucket_name
}

output "bucket_arn" {
  description = "ARN of the created data lake bucket"
  value       = module.data_lake.bucket_arn
}

output "s3_paths" {
  description = "S3 paths for data access"
  value       = module.data_lake.s3_paths
}