# Lambda Factory Module - Dynamic Lambda Function Creation
# This module implements the "Lambda Factory" pattern that automatically discovers
# analytics scripts and creates corresponding containerized Lambda functions.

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
  }
}

# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Discover analytics scripts using fileset
locals {
  # Discover R scripts (exclude templates starting with _)
  r_scripts_all = var.analytics_path != "" ? fileset("${var.analytics_path}/r", "*.R") : []
  r_scripts = [for s in local.r_scripts_all : s if !startswith(s, "_")]
  
  # Discover Python scripts (exclude templates starting with _)
  python_scripts_all = var.analytics_path != "" ? fileset("${var.analytics_path}/python", "*.py") : []
  python_scripts = [for s in local.python_scripts_all : s if !startswith(s, "_")]
  
  # Create unified function map
  all_functions = merge(
    # R functions
    {
      for script in local.r_scripts : 
      replace(script, ".R", "") => {
        runtime      = "r"
        handler      = "handler"
        source_path  = "${var.analytics_path}/r/${script}"
        script_name  = script
        function_name = "${var.function_name_prefix}-r-${replace(replace(script, ".R", ""), "_", "-")}"
      }
    },
    # Python functions
    {
      for script in local.python_scripts : 
      replace(script, ".py", "") => {
        runtime      = "python"
        handler      = "handler.main"
        source_path  = "${var.analytics_path}/python/${script}"
        script_name  = script
        function_name = "${var.function_name_prefix}-python-${replace(replace(script, ".py", ""), "_", "-")}"
      }
    }
  )
}

# ECR repositories for container images
resource "aws_ecr_repository" "function_repos" {
  for_each = local.all_functions
  
  name                 = each.value.function_name
  image_tag_mutability = "MUTABLE"
  
  image_scanning_configuration {
    scan_on_push = true
  }
  
  encryption_configuration {
    encryption_type = "AES256"
  }
  
  tags = merge(var.tags, {
    Name     = each.value.function_name
    Runtime  = each.value.runtime
    Purpose  = "analytics-function"
  })
}

# ECR lifecycle policies to manage image storage costs
resource "aws_ecr_lifecycle_policy" "function_repo_policy" {
  for_each = aws_ecr_repository.function_repos
  
  repository = each.value.name
  
  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Delete untagged images older than 1 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

# IAM role for Lambda functions
resource "aws_iam_role" "lambda_execution_role" {
  for_each = local.all_functions
  
  name = "${each.value.function_name}-execution-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name     = "${each.value.function_name}-execution-role"
    Runtime  = each.value.runtime
    Purpose  = "lambda-execution"
  })
}

# Basic Lambda execution policy
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  for_each = aws_iam_role.lambda_execution_role
  
  role       = each.value.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# S3 data access policy for Lambda functions (least-privilege)
resource "aws_iam_role_policy" "lambda_s3_access" {
  for_each = aws_iam_role.lambda_execution_role
  
  name = "${each.value.name}-s3-access"
  role = each.value.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadDataLakeObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion"
        ]
        Resource = [
          "${var.data_lake_config.bucket_arn}/${var.data_lake_config.raw_data_prefix}*",
          "${var.data_lake_config.bucket_arn}/${var.data_lake_config.processed_data_prefix}*"
        ]
        Condition = {
          StringEquals = {
            "s3:ExistingObjectTag/Environment" = var.environment
          }
        }
      },
      {
        Sid    = "ListDataLakeBucket"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = var.data_lake_config.bucket_arn
        Condition = {
          StringLike = {
            "s3:prefix" = [
              "${var.data_lake_config.raw_data_prefix}*",
              "${var.data_lake_config.processed_data_prefix}*"
            ]
          }
        }
      },
      {
        Sid    = "WriteProcessedData"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:PutObjectAcl",
          "s3:PutObjectTagging"
        ]
        Resource = [
          "${var.data_lake_config.bucket_arn}/${var.data_lake_config.processed_data_prefix}*",
          "${var.data_lake_config.bucket_arn}/${var.data_lake_config.temp_data_prefix}*"
        ]
        Condition = {
          StringEquals = {
            "s3:x-amz-server-side-encryption" = "AES256"
          }
        }
      },
      {
        Sid    = "DeleteTempData"
        Effect = "Allow"
        Action = [
          "s3:DeleteObject"
        ]
        Resource = [
          "${var.data_lake_config.bucket_arn}/${var.data_lake_config.temp_data_prefix}*"
        ]
      }
    ]
  })
}

# Bedrock access policy for AI integration (least-privilege)
resource "aws_iam_role_policy" "lambda_bedrock_access" {
  for_each = var.enable_bedrock_integration ? aws_iam_role.lambda_execution_role : {}
  
  name = "${each.value.name}-bedrock-access"
  role = each.value.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "InvokeBedrockAgent"
        Effect = "Allow"
        Action = [
          "bedrock:InvokeAgent"
        ]
        Resource = [
          "arn:aws:bedrock:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:agent/${var.bedrock_agent_id}"
        ]
        Condition = {
          StringEquals = {
            "bedrock:source" = "lambda"
          }
        }
      },
      {
        Sid    = "InvokeBedrockModel"
        Effect = "Allow"
        Action = [
          "bedrock:InvokeModel"
        ]
        Resource = [
          "arn:aws:bedrock:${data.aws_region.current.name}::foundation-model/anthropic.claude-3-haiku-20240307-v1:0"
        ]
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = data.aws_region.current.name
          }
        }
      }
    ]
  })
}

# Secrets Manager access for Slack integration (least-privilege)
resource "aws_iam_role_policy" "lambda_secrets_access" {
  for_each = var.enable_slack_integration ? aws_iam_role.lambda_execution_role : {}
  
  name = "${each.value.name}-secrets-access"
  role = each.value.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "GetSlackWebhookSecret"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = [
          "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:${var.slack_webhook_secret_name}*"
        ]
        Condition = {
          StringEquals = {
            "secretsmanager:ResourceTag/Purpose" = "workshop-slack-integration"
          }
        }
      }
    ]
  })
}

# CloudWatch log groups for Lambda functions
resource "aws_cloudwatch_log_group" "lambda_logs" {
  for_each = local.all_functions
  
  name              = "/aws/lambda/${each.value.function_name}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name     = "${each.value.function_name}-logs"
    Runtime  = each.value.runtime
    Purpose  = "lambda-logging"
  })
}

# Docker image build and push with caching optimization
resource "null_resource" "docker_build_and_push" {
  for_each = local.all_functions
  
  triggers = {
    source_hash = filemd5(each.value.source_path)
    dockerfile_hash = each.value.runtime == "python" ? filemd5("${path.module}/dockerfiles/Dockerfile.python") : filemd5("${path.module}/dockerfiles/Dockerfile.r")
    requirements_hash = each.value.runtime == "python" ? filemd5("${path.module}/dockerfiles/requirements.python.txt") : "r-static"
    handler_hash = each.value.runtime == "python" ? filemd5("${path.module}/dockerfiles/handler.python.py") : filemd5("${path.module}/dockerfiles/handler.r.R")
    bootstrap_hash = each.value.runtime == "r" ? filemd5("${path.module}/dockerfiles/bootstrap.r") : "python-static"
  }
  
  provisioner "local-exec" {
    working_dir = "${path.root}/.."
    command = <<-EOT
      set -e
      
      # Performance monitoring
      BUILD_START=$(date +%s)
      echo "Starting optimized build for ${each.value.function_name}..."
      
      # Login to ECR
      aws ecr get-login-password --region ${data.aws_region.current.name} --profile ${var.aws_profile} | docker login --username AWS --password-stdin ${data.aws_caller_identity.current.account_id}.dkr.ecr.${data.aws_region.current.name}.amazonaws.com || true
      
      # Check if base image exists for caching
      BASE_IMAGE_TAG="${each.value.runtime}-base-$(echo '${each.value.runtime == "python" ? filemd5("${path.module}/dockerfiles/requirements.python.txt") : "r-static"}' | cut -c1-8)"
      BASE_IMAGE_URI="${aws_ecr_repository.function_repos[each.key].repository_url}:$BASE_IMAGE_TAG"
      
      # Try to pull existing base image for cache
      docker pull $BASE_IMAGE_URI 2>/dev/null || echo "No cached base image found"
      
      # Build with cache optimization and performance flags
      docker build \
        -f terraform/modules/lambda-factory/dockerfiles/Dockerfile.${each.value.runtime} \
        -t ${aws_ecr_repository.function_repos[each.key].repository_url}:latest \
        -t $BASE_IMAGE_URI \
        --build-arg SCRIPT_NAME=${each.value.script_name} \
        --build-arg SOURCE_PATH=${each.value.source_path} \
        --cache-from $BASE_IMAGE_URI \
        --build-arg BUILDKIT_INLINE_CACHE=1 \
        --platform linux/amd64 \
        .
      
      # Push both latest and base cache images
      docker push ${aws_ecr_repository.function_repos[each.key].repository_url}:latest
      docker push $BASE_IMAGE_URI
      
      # Performance reporting
      BUILD_END=$(date +%s)
      BUILD_TIME=$((BUILD_END - BUILD_START))
      echo "Build completed for ${each.value.function_name} in $BUILD_TIME seconds"
      
      # Image size reporting
      IMAGE_SIZE=$(docker images ${aws_ecr_repository.function_repos[each.key].repository_url}:latest --format "table {{.Size}}" | tail -n 1)
      echo "Final image size: $IMAGE_SIZE"
    EOT
  }
  
  depends_on = [aws_ecr_repository.function_repos]
}

# Lambda functions with performance optimizations
resource "aws_lambda_function" "analytics_functions" {
  for_each = local.all_functions
  
  function_name = each.value.function_name
  role         = aws_iam_role.lambda_execution_role[each.key].arn
  
  package_type = "Image"
  image_uri    = "${aws_ecr_repository.function_repos[each.key].repository_url}:latest"
  
  # Performance optimized settings
  memory_size = var.lambda_memory_size
  timeout     = var.lambda_timeout
  
  # Reserved concurrency for predictable performance
  reserved_concurrent_executions = var.enable_reserved_concurrency ? var.reserved_concurrency_limit : null
  
  # Dead letter queue for error handling
  dead_letter_config {
    target_arn = aws_sqs_queue.lambda_dlq[each.key].arn
  }
  
  environment {
    variables = merge(
      var.data_lake_config.lambda_environment_variables,
      {
        RUNTIME                = each.value.runtime
        FUNCTION_NAME         = each.value.function_name
        BEDROCK_AGENT_ID      = var.bedrock_agent_id
        SLACK_WEBHOOK_SECRET  = var.slack_webhook_secret_name
        LOG_LEVEL            = var.log_level
        # Performance optimization flags
        AWS_LAMBDA_EXEC_WRAPPER = each.value.runtime == "python" ? "/opt/bootstrap-performance" : ""
        LAMBDA_MEMORY_SIZE    = tostring(var.lambda_memory_size)
        ENABLE_PERFORMANCE_MONITORING = "true"
        # Runtime-specific optimizations
        PYTHONOPTIMIZE       = each.value.runtime == "python" ? "2" : ""
        PYTHONHASHSEED       = each.value.runtime == "python" ? "0" : ""
        R_COMPILE_PKGS       = each.value.runtime == "r" ? "0" : ""
        R_DISABLE_HTTPD      = each.value.runtime == "r" ? "1" : ""
        OMP_NUM_THREADS      = "1"
      },
      var.additional_environment_variables
    )
  }
  
  tags = merge(var.tags, {
    Name     = each.value.function_name
    Runtime  = each.value.runtime
    Purpose  = "analytics-function"
    PerformanceOptimized = "true"
  })
  
  depends_on = [
    null_resource.docker_build_and_push,
    aws_cloudwatch_log_group.lambda_logs
  ]
}

# Dead letter queues for error handling and monitoring
resource "aws_sqs_queue" "lambda_dlq" {
  for_each = local.all_functions
  
  name                      = "${each.value.function_name}-dlq"
  message_retention_seconds = 1209600  # 14 days
  
  tags = merge(var.tags, {
    Name    = "${each.value.function_name}-dlq"
    Purpose = "lambda-error-handling"
  })
}

# IAM policy for DLQ access
resource "aws_iam_role_policy" "lambda_dlq_access" {
  for_each = aws_iam_role.lambda_execution_role
  
  name = "${each.value.name}-dlq-access"
  role = each.value.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:SendMessage"
        ]
        Resource = aws_sqs_queue.lambda_dlq[each.key].arn
      }
    ]
  })
}

# Lambda function URLs for easy testing (optional)
resource "aws_lambda_function_url" "function_urls" {
  for_each = var.enable_function_urls ? aws_lambda_function.analytics_functions : {}
  
  function_name      = each.value.function_name
  authorization_type = "NONE"  # For workshop purposes only
  
  cors {
    allow_credentials = false
    allow_methods     = ["GET", "POST"]
    allow_origins     = ["*"]
    expose_headers    = ["date", "keep-alive"]
    max_age          = 86400
  }
}

# Enhanced CloudWatch alarms for performance monitoring
resource "aws_cloudwatch_metric_alarm" "lambda_error_rate" {
  for_each = var.enable_monitoring ? aws_lambda_function.analytics_functions : {}
  
  alarm_name          = "${each.value.function_name}-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "Lambda function error rate is too high"
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    FunctionName = each.value.function_name
  }
  
  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "lambda_duration" {
  for_each = var.enable_monitoring ? aws_lambda_function.analytics_functions : {}
  
  alarm_name          = "${each.value.function_name}-duration"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Average"
  threshold           = tostring(var.lambda_timeout * 1000 * 0.8)  # 80% of timeout
  alarm_description   = "Lambda function duration is approaching timeout"
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    FunctionName = each.value.function_name
  }
  
  tags = var.tags
}

# Cold start monitoring
resource "aws_cloudwatch_metric_alarm" "lambda_cold_starts" {
  for_each = var.enable_monitoring ? aws_lambda_function.analytics_functions : {}
  
  alarm_name          = "${each.value.function_name}-cold-starts"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "3"
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Maximum"
  threshold           = tostring(var.cold_start_threshold_ms)
  alarm_description   = "Lambda function experiencing frequent cold starts"
  treat_missing_data  = "notBreaching"
  
  dimensions = {
    FunctionName = each.value.function_name
  }
  
  tags = var.tags
}

# Memory utilization monitoring
resource "aws_cloudwatch_log_metric_filter" "memory_utilization" {
  for_each = var.enable_monitoring ? aws_lambda_function.analytics_functions : {}
  
  name           = "${each.value.function_name}-memory-utilization"
  log_group_name = aws_cloudwatch_log_group.lambda_logs[each.key].name
  pattern        = "[report_label=\"REPORT\", request_id, duration_label=\"Duration:\", duration_value, duration_unit=\"ms\", billed_duration_label_1=\"Billed\", billed_duration_label_2=\"Duration:\", billed_duration_value, billed_duration_unit=\"ms\", memory_size_label_1=\"Memory\", memory_size_label_2=\"Size:\", memory_size_value, memory_size_unit=\"MB\", max_memory_used_label_1=\"Max\", max_memory_used_label_2=\"Memory\", max_memory_used_label_3=\"Used:\", max_memory_used_value, max_memory_used_unit=\"MB\"]"
  
  metric_transformation {
    name      = "MemoryUtilization"
    namespace = "Lambda/Performance"
    value     = "$max_memory_used_value"
  }
}

# Performance dashboard
resource "aws_cloudwatch_dashboard" "lambda_performance" {
  count = var.enable_monitoring ? 1 : 0
  
  dashboard_name = "${var.function_name_prefix}-performance-dashboard"
  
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
            for func_key, func in local.all_functions : [
              "AWS/Lambda", "Duration", "FunctionName", func.function_name
            ]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Lambda Function Duration"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            for func_key, func in local.all_functions : [
              "AWS/Lambda", "Invocations", "FunctionName", func.function_name
            ]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Lambda Function Invocations"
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
            for func_key, func in local.all_functions : [
              "AWS/Lambda", "Errors", "FunctionName", func.function_name
            ]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Lambda Function Errors"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        
        properties = {
          metrics = [
            for func_key, func in local.all_functions : [
              "Lambda/Performance", "MemoryUtilization", "FunctionName", func.function_name
            ]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Memory Utilization (%)"
          period  = 300
        }
      }
    ]
  })
}