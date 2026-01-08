# Outputs for Data Lake Module

output "bucket_name" {
  description = "Name of the created S3 data lake bucket"
  value       = aws_s3_bucket.data_lake.bucket
}

output "bucket_arn" {
  description = "ARN of the created S3 data lake bucket"
  value       = aws_s3_bucket.data_lake.arn
}

output "bucket_id" {
  description = "ID of the created S3 data lake bucket"
  value       = aws_s3_bucket.data_lake.id
}

output "bucket_domain_name" {
  description = "Domain name of the S3 bucket"
  value       = aws_s3_bucket.data_lake.bucket_domain_name
}

output "bucket_regional_domain_name" {
  description = "Regional domain name of the S3 bucket"
  value       = aws_s3_bucket.data_lake.bucket_regional_domain_name
}

output "bucket_hosted_zone_id" {
  description = "Route 53 Hosted Zone ID for the S3 bucket"
  value       = aws_s3_bucket.data_lake.hosted_zone_id
}

output "bucket_region" {
  description = "AWS region where the bucket is located"
  value       = aws_s3_bucket.data_lake.region
}

output "bucket_website_endpoint" {
  description = "Website endpoint for the S3 bucket (if website hosting is enabled)"
  value       = aws_s3_bucket.data_lake.website_endpoint
}

output "bucket_website_domain" {
  description = "Website domain for the S3 bucket (if website hosting is enabled)"
  value       = aws_s3_bucket.data_lake.website_domain
}

output "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group for S3 access logs (if enabled)"
  value       = var.enable_access_logging ? aws_cloudwatch_log_group.s3_access_logs[0].name : null
}

output "cloudwatch_log_group_arn" {
  description = "ARN of the CloudWatch log group for S3 access logs (if enabled)"
  value       = var.enable_access_logging ? aws_cloudwatch_log_group.s3_access_logs[0].arn : null
}

output "sample_data_keys" {
  description = "List of S3 keys for uploaded sample data files"
  value       = var.upload_sample_data ? keys(aws_s3_object.sample_data_upload) : []
}

output "data_lake_policy_document" {
  description = "IAM policy document for Lambda access to the data lake"
  value       = length(var.lambda_role_arns) > 0 ? data.aws_iam_policy_document.lambda_data_access[0].json : null
}

output "bucket_policy_id" {
  description = "ID of the S3 bucket policy"
  value       = length(var.lambda_role_arns) > 0 ? aws_s3_bucket_policy.data_lake_policy[0].id : null
}

# Computed values for use by other modules
output "raw_data_prefix" {
  description = "S3 prefix for raw data storage"
  value       = "raw/"
}

output "processed_data_prefix" {
  description = "S3 prefix for processed data storage"
  value       = "processed/"
}

output "temp_data_prefix" {
  description = "S3 prefix for temporary data storage"
  value       = "temp/"
}

output "sample_dataset_prefix" {
  description = "S3 prefix for sample dataset"
  value       = "raw/sample-dataset/"
}

# Data lake configuration summary
output "data_lake_config" {
  description = "Summary of data lake configuration for use by analytics functions"
  value = {
    bucket_name                = aws_s3_bucket.data_lake.bucket
    bucket_arn                 = aws_s3_bucket.data_lake.arn
    region                     = data.aws_region.current.name
    raw_data_prefix           = "raw/"
    processed_data_prefix     = "processed/"
    temp_data_prefix          = "temp/"
    sample_dataset_prefix     = "raw/sample-dataset/"
    versioning_enabled        = var.enable_versioning
    encryption_enabled        = true
    lifecycle_rules_enabled   = true
    public_access_blocked     = var.enable_public_access_block
    
    # Lambda environment variables
    lambda_environment_variables = {
      DATA_BUCKET_NAME          = aws_s3_bucket.data_lake.bucket
      DATA_BUCKET_REGION        = data.aws_region.current.name
      RAW_DATA_PREFIX          = "raw/"
      PROCESSED_DATA_PREFIX    = "processed/"
      TEMP_DATA_PREFIX         = "temp/"
      SAMPLE_DATASET_PREFIX    = "raw/sample-dataset/"
    }
  }
}

# Environment variables for Lambda functions
output "lambda_environment_variables" {
  description = "Environment variables to be set in Lambda functions for data lake access"
  value = {
    DATA_BUCKET_NAME          = aws_s3_bucket.data_lake.bucket
    DATA_BUCKET_REGION        = data.aws_region.current.name
    RAW_DATA_PREFIX          = "raw/"
    PROCESSED_DATA_PREFIX    = "processed/"
    TEMP_DATA_PREFIX         = "temp/"
    SAMPLE_DATASET_PREFIX    = "raw/sample-dataset/"
  }
}

# S3 paths for common data access patterns
output "s3_paths" {
  description = "Common S3 paths for data access"
  value = {
    raw_data_path         = "s3://${aws_s3_bucket.data_lake.bucket}/raw/"
    processed_data_path   = "s3://${aws_s3_bucket.data_lake.bucket}/processed/"
    sample_dataset_path   = "s3://${aws_s3_bucket.data_lake.bucket}/raw/sample-dataset/"
    temp_data_path        = "s3://${aws_s3_bucket.data_lake.bucket}/temp/"
  }
}