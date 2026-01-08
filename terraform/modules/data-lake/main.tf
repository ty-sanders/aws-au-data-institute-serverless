# Data Lake Module - S3 Infrastructure for Analytics Workshop
# This module creates the S3-based data lake with proper security, lifecycle policies,
# and permissions for Lambda function access.

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Random suffix for bucket name to ensure global uniqueness
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# S3 bucket for the data lake
resource "aws_s3_bucket" "data_lake" {
  bucket = "${var.bucket_name}-${random_id.bucket_suffix.hex}"

  tags = merge(var.tags, {
    Name        = "Data Lake Analytics Workshop"
    Purpose     = "Educational data lake for serverless analytics"
    Component   = "data-storage"
  })
}

# Enable versioning for data protection
resource "aws_s3_bucket_versioning" "data_lake_versioning" {
  bucket = aws_s3_bucket.data_lake.id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption configuration
resource "aws_s3_bucket_server_side_encryption_configuration" "data_lake_encryption" {
  bucket = aws_s3_bucket.data_lake.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# Block public access for security
resource "aws_s3_bucket_public_access_block" "data_lake_pab" {
  bucket = aws_s3_bucket.data_lake.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle configuration for cost optimization
resource "aws_s3_bucket_lifecycle_configuration" "data_lake_lifecycle" {
  bucket = aws_s3_bucket.data_lake.id

  rule {
    id     = "workshop_data_lifecycle"
    status = "Enabled"

    filter {
      prefix = ""
    }

    # Transition to Intelligent Tiering after 30 days
    transition {
      days          = 30
      storage_class = "INTELLIGENT_TIERING"
    }

    # Transition to Glacier after 90 days
    transition {
      days          = 90
      storage_class = "GLACIER"
    }

    # Delete old versions after 30 days
    noncurrent_version_expiration {
      noncurrent_days = 30
    }

    # Clean up incomplete multipart uploads
    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }

  # Separate rule for temporary/test data
  rule {
    id     = "temp_data_cleanup"
    status = "Enabled"

    filter {
      prefix = "temp/"
    }

    expiration {
      days = 7
    }
  }
}

# IAM policy document for Lambda access (only create if Lambda roles are provided)
data "aws_iam_policy_document" "lambda_data_access" {
  count = length(var.lambda_role_arns) > 0 ? 1 : 0

  statement {
    sid    = "AllowLambdaReadAccess"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = var.lambda_role_arns
    }

    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]

    resources = [
      aws_s3_bucket.data_lake.arn,
      "${aws_s3_bucket.data_lake.arn}/*"
    ]

    condition {
      test     = "StringLike"
      variable = "s3:prefix"
      values   = ["raw/*", "processed/*"]
    }
  }

  statement {
    sid    = "AllowLambdaWriteToProcessed"
    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = var.lambda_role_arns
    }

    actions = [
      "s3:PutObject",
      "s3:PutObjectAcl",
      "s3:DeleteObject"
    ]

    resources = [
      "${aws_s3_bucket.data_lake.arn}/processed/*",
      "${aws_s3_bucket.data_lake.arn}/temp/*"
    ]
  }
}

# Bucket policy for Lambda access (only create if Lambda roles are provided)
resource "aws_s3_bucket_policy" "data_lake_policy" {
  count  = length(var.lambda_role_arns) > 0 ? 1 : 0
  bucket = aws_s3_bucket.data_lake.id
  policy = data.aws_iam_policy_document.lambda_data_access[0].json

  depends_on = [aws_s3_bucket_public_access_block.data_lake_pab]
}

# CloudWatch log group for S3 access logging (optional)
resource "aws_cloudwatch_log_group" "s3_access_logs" {
  count             = var.enable_access_logging ? 1 : 0
  name              = "/aws/s3/${aws_s3_bucket.data_lake.bucket}"
  retention_in_days = 30

  tags = var.tags
}

# S3 bucket notification for Lambda triggers (optional)
resource "aws_s3_bucket_notification" "data_lake_notifications" {
  count  = var.enable_lambda_triggers ? 1 : 0
  bucket = aws_s3_bucket.data_lake.id

  dynamic "lambda_function" {
    for_each = var.lambda_trigger_configs
    content {
      lambda_function_arn = lambda_function.value.function_arn
      events              = lambda_function.value.events
      filter_prefix       = lambda_function.value.filter_prefix
      filter_suffix       = lambda_function.value.filter_suffix
    }
  }
}

# Upload sample data if enabled
resource "aws_s3_object" "sample_data_upload" {
  for_each = var.upload_sample_data ? local.sample_data_files : {}

  bucket = aws_s3_bucket.data_lake.bucket
  key    = each.key
  source = each.value.source_path
  etag   = filemd5(each.value.source_path)

  tags = merge(var.tags, {
    DataType = "sample"
    Purpose  = "workshop-demo"
  })

  depends_on = [aws_s3_bucket_public_access_block.data_lake_pab]
}

# Local values for sample data file mapping
locals {
  sample_data_files = var.sample_data_path != "" ? {
    for file_path in fileset(var.sample_data_path, "**/*.parquet") :
    "raw/sample-dataset/${file_path}" => {
      source_path = "${var.sample_data_path}/${file_path}"
    }
  } : {}
}

# Data source to get current AWS account ID
data "aws_caller_identity" "current" {}

# Data source to get current AWS region
data "aws_region" "current" {}