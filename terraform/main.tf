# Main Terraform Configuration for Data Lake Analytics Workshop
# This configuration orchestrates all modules to create a complete workshop environment

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.1"
    }
  }
  
  # Backend configuration for state management
  # For workshop deployment, using local state
  # backend "s3" {
  #   # Configure these values in terraform init or via backend config file
  #   # bucket = "your-terraform-state-bucket"
  #   # key    = "workshop/terraform.tfstate"
  #   # region = "us-east-1"
  # }
}

# Configure AWS provider
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
  
  default_tags {
    tags = local.common_tags
  }
}

# Configure Docker provider for container builds
provider "docker" {
  registry_auth {
    address  = data.aws_ecr_authorization_token.token.proxy_endpoint
    username = data.aws_ecr_authorization_token.token.user_name
    password = data.aws_ecr_authorization_token.token.password
  }
}

# Data sources
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_ecr_authorization_token" "token" {}

# Local values
locals {
  common_tags = {
    Project     = "data-lake-analytics-workshop"
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "aws-au-data-institute-serverless"
    Owner       = "workshop-admin"
  }
  
  # Workshop configuration
  workshop_name = "${var.project_name}-${var.environment}"
}

# 1. Data Lake Infrastructure (initial creation without Lambda access)
module "data_lake" {
  source = "./modules/data-lake"
  
  bucket_name         = "${local.workshop_name}-data-lake"
  upload_sample_data  = var.upload_sample_data
  sample_data_path    = var.sample_data_path
  
  enable_access_logging = var.enable_monitoring
  
  lifecycle_rules = {
    intelligent_tiering_days = 30
    glacier_transition_days  = 90
    version_expiration_days  = 30
  }
  
  # Initially empty - will be updated after Lambda Factory is created
  lambda_role_arns = []
  
  tags = local.common_tags
}

# 2. Bedrock AI Agent (conditional)
module "bedrock_agent" {
  count  = var.enable_bedrock_integration ? 1 : 0
  source = "./modules/bedrock-agent"
  
  agent_name              = "${local.workshop_name}-analytics-ai"
  agent_description       = "AI agent for analyzing data lake analytics results"
  foundation_model_id     = var.bedrock_model_id
  
  enable_logging         = var.enable_monitoring
  log_retention_days     = var.log_retention_days
  create_test_function   = var.create_test_functions
  
  tags = local.common_tags
}

# 3. Slack Integration (conditional)
module "slack_integration" {
  count  = var.enable_slack_integration ? 1 : 0
  source = "./modules/slack-integration"
  
  integration_name      = local.workshop_name
  webhook_secret_name   = "${local.workshop_name}/slack-webhook-url"
  webhook_url          = var.slack_webhook_url
  slack_channel        = var.slack_channel
  
  create_lambda_layer      = true
  create_formatter_function = var.create_test_functions
  enable_logging          = var.enable_monitoring
  log_retention_days      = var.log_retention_days
  
  tags = local.common_tags
}

# 4. Lambda Factory (depends on other modules)
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  analytics_path         = var.analytics_path
  function_name_prefix   = local.workshop_name
  data_lake_config      = module.data_lake.data_lake_config
  aws_profile           = var.aws_profile
  
  # Performance configuration
  lambda_memory_size = var.lambda_memory_size
  lambda_timeout     = var.lambda_timeout
  log_retention_days = var.log_retention_days
  
  # Integration configuration
  enable_bedrock_integration = var.enable_bedrock_integration
  bedrock_agent_id          = var.enable_bedrock_integration ? module.bedrock_agent[0].agent_id : ""
  
  enable_slack_integration  = var.enable_slack_integration
  slack_webhook_secret_name = var.enable_slack_integration ? module.slack_integration[0].webhook_secret_name : ""
  
  # Development features
  enable_function_urls = var.enable_function_urls
  enable_monitoring   = var.enable_monitoring
  
  tags = local.common_tags
  
  depends_on = [
    module.data_lake
  ]
}

# 5. Update data lake with Lambda role ARNs (circular dependency resolution)
resource "aws_s3_bucket_policy" "lambda_access_update" {
  bucket = module.data_lake.bucket_name
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowLambdaListBucket"
        Effect = "Allow"
        Principal = {
          AWS = module.lambda_factory.lambda_role_arns
        }
        Action = [
          "s3:ListBucket"
        ]
        Resource = module.data_lake.bucket_arn
        Condition = {
          StringLike = {
            "s3:prefix" = [
              "${module.data_lake.raw_data_prefix}*",
              "${module.data_lake.processed_data_prefix}*"
            ]
          }
        }
      },
      {
        Sid    = "AllowLambdaGetBucketLocation"
        Effect = "Allow"
        Principal = {
          AWS = module.lambda_factory.lambda_role_arns
        }
        Action = [
          "s3:GetBucketLocation"
        ]
        Resource = module.data_lake.bucket_arn
      },
      {
        Sid    = "AllowLambdaReadObjects"
        Effect = "Allow"
        Principal = {
          AWS = module.lambda_factory.lambda_role_arns
        }
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = [
          "${module.data_lake.bucket_arn}/${module.data_lake.raw_data_prefix}*",
          "${module.data_lake.bucket_arn}/${module.data_lake.processed_data_prefix}*"
        ]
      },
      {
        Sid    = "AllowLambdaWriteToProcessed"
        Effect = "Allow"
        Principal = {
          AWS = module.lambda_factory.lambda_role_arns
        }
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:DeleteObject"
        ]
        Resource = [
          "${module.data_lake.bucket_arn}/${module.data_lake.processed_data_prefix}*",
          "${module.data_lake.bucket_arn}/${module.data_lake.temp_data_prefix}*"
        ]
      }
    ]
  })
  
  depends_on = [module.lambda_factory]
}

# 6. CloudWatch Dashboard (optional)
resource "aws_cloudwatch_dashboard" "workshop_dashboard" {
  count          = var.create_monitoring_dashboard ? 1 : 0
  dashboard_name = "${local.workshop_name}-dashboard"
  
  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/Lambda", "Invocations", "FunctionName", "ALL"],
            [".", "Duration", ".", "."],
            [".", "Errors", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.aws_region
          title   = "Lambda Function Metrics"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            ["AWS/S3", "BucketSizeBytes", "BucketName", module.data_lake.bucket_name, "StorageType", "StandardStorage"],
            [".", "NumberOfObjects", ".", ".", ".", "AllStorageTypes"]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.aws_region
          title   = "Data Lake Storage Metrics"
          period  = 86400
        }
      }
    ]
  })
}

# 7. SNS Topic for Workshop Notifications (optional)
resource "aws_sns_topic" "workshop_notifications" {
  count = var.create_notification_topic ? 1 : 0
  name  = "${local.workshop_name}-notifications"
  
  tags = local.common_tags
}

resource "aws_sns_topic_subscription" "email_notifications" {
  count     = var.create_notification_topic && var.notification_email != "" ? 1 : 0
  topic_arn = aws_sns_topic.workshop_notifications[0].arn
  protocol  = "email"
  endpoint  = var.notification_email
}