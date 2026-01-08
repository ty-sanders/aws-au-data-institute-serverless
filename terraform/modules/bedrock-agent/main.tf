# Bedrock Agent Module - AI-Powered Result Summarization
# This module creates a Bedrock agent configured for analyzing and summarizing
# dataframe results from analytics functions.

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# IAM role for Bedrock agent
resource "aws_iam_role" "bedrock_agent_role" {
  name = "${var.agent_name}-execution-role"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "bedrock.amazonaws.com"
        }
      }
    ]
  })
  
  tags = merge(var.tags, {
    Name    = "${var.agent_name}-execution-role"
    Purpose = "bedrock-agent-execution"
  })
}

# IAM policy for Bedrock agent to invoke foundation models
resource "aws_iam_role_policy" "bedrock_agent_model_policy" {
  name = "${var.agent_name}-model-access"
  role = aws_iam_role.bedrock_agent_role.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "bedrock:InvokeModel"
        ]
        Resource = [
          "arn:aws:bedrock:${data.aws_region.current.name}::foundation-model/${var.foundation_model_id}"
        ]
      }
    ]
  })
}

# S3 bucket for agent artifacts (optional)
resource "aws_s3_bucket" "agent_artifacts" {
  count  = var.create_artifacts_bucket ? 1 : 0
  bucket = "${var.agent_name}-artifacts-${random_id.bucket_suffix[0].hex}"
  
  tags = merge(var.tags, {
    Name    = "${var.agent_name}-artifacts"
    Purpose = "bedrock-agent-artifacts"
  })
}

resource "random_id" "bucket_suffix" {
  count       = var.create_artifacts_bucket ? 1 : 0
  byte_length = 4
}

# S3 bucket versioning
resource "aws_s3_bucket_versioning" "agent_artifacts_versioning" {
  count  = var.create_artifacts_bucket ? 1 : 0
  bucket = aws_s3_bucket.agent_artifacts[0].id
  
  versioning_configuration {
    status = "Enabled"
  }
}

# S3 bucket encryption
resource "aws_s3_bucket_server_side_encryption_configuration" "agent_artifacts_encryption" {
  count  = var.create_artifacts_bucket ? 1 : 0
  bucket = aws_s3_bucket.agent_artifacts[0].id
  
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

# S3 bucket public access block
resource "aws_s3_bucket_public_access_block" "agent_artifacts_pab" {
  count  = var.create_artifacts_bucket ? 1 : 0
  bucket = aws_s3_bucket.agent_artifacts[0].id
  
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Agent instruction template
locals {
  agent_instruction = var.custom_instruction != "" ? var.custom_instruction : templatefile("${path.module}/templates/agent_instruction.txt", {
    agent_name = var.agent_name
    model_id   = var.foundation_model_id
  })
}

# Bedrock agent
resource "aws_bedrockagent_agent" "analytics_agent" {
  agent_name              = var.agent_name
  agent_resource_role_arn = aws_iam_role.bedrock_agent_role.arn
  foundation_model        = var.foundation_model_id
  instruction             = local.agent_instruction
  description             = var.agent_description
  
  idle_session_ttl_in_seconds = var.idle_session_ttl
  
  dynamic "prompt_override_configuration" {
    for_each = var.enable_prompt_override ? [1] : []
    content {
      prompt_configurations {
        prompt_type     = "PRE_PROCESSING"
        prompt_state    = "ENABLED"
        prompt_creation_mode = "OVERRIDDEN"
        base_prompt_template = var.preprocessing_prompt_template
      }
      
      prompt_configurations {
        prompt_type     = "ORCHESTRATION"
        prompt_state    = "ENABLED"
        prompt_creation_mode = "OVERRIDDEN"
        base_prompt_template = var.orchestration_prompt_template
      }
    }
  }
  
  tags = var.tags
}

# Bedrock agent alias
resource "aws_bedrockagent_agent_alias" "analytics_agent_alias" {
  agent_alias_name = var.agent_alias_name
  agent_id         = aws_bedrockagent_agent.analytics_agent.agent_id
  description      = "Alias for ${var.agent_name} agent"
  
  tags = var.tags
}

# Prepare the agent (this triggers the agent preparation)
resource "aws_bedrockagent_agent_alias" "analytics_agent_prepared" {
  agent_alias_name = "${var.agent_alias_name}-prepared"
  agent_id         = aws_bedrockagent_agent.analytics_agent.agent_id
  description      = "Prepared alias for ${var.agent_name} agent"
  
  depends_on = [aws_bedrockagent_agent_alias.analytics_agent_alias]
  
  tags = var.tags
}

# CloudWatch log group for agent logs
resource "aws_cloudwatch_log_group" "agent_logs" {
  count             = var.enable_logging ? 1 : 0
  name              = "/aws/bedrock/agent/${var.agent_name}"
  retention_in_days = var.log_retention_days
  
  tags = merge(var.tags, {
    Name    = "${var.agent_name}-logs"
    Purpose = "bedrock-agent-logging"
  })
}

# IAM policy for agent logging (if enabled)
resource "aws_iam_role_policy" "bedrock_agent_logging_policy" {
  count = var.enable_logging ? 1 : 0
  name  = "${var.agent_name}-logging-policy"
  role  = aws_iam_role.bedrock_agent_role.id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = [
          aws_cloudwatch_log_group.agent_logs[0].arn,
          "${aws_cloudwatch_log_group.agent_logs[0].arn}:*"
        ]
      }
    ]
  })
}

# Lambda function for testing agent (optional)
resource "aws_lambda_function" "agent_test_function" {
  count = var.create_test_function ? 1 : 0
  
  filename         = data.archive_file.agent_test_zip[0].output_path
  function_name    = "${var.agent_name}-test-function"
  role            = aws_iam_role.agent_test_role[0].arn
  handler         = "index.handler"
  runtime         = "python3.11"
  timeout         = 60
  
  source_code_hash = data.archive_file.agent_test_zip[0].output_base64sha256
  
  environment {
    variables = {
      AGENT_ID       = aws_bedrockagent_agent.analytics_agent.agent_id
      AGENT_ALIAS_ID = aws_bedrockagent_agent_alias.analytics_agent_alias.agent_alias_id
      AWS_REGION     = data.aws_region.current.name
    }
  }
  
  tags = merge(var.tags, {
    Name    = "${var.agent_name}-test-function"
    Purpose = "bedrock-agent-testing"
  })
}

# Test function code
data "archive_file" "agent_test_zip" {
  count       = var.create_test_function ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/agent_test_function.zip"
  
  source {
    content = templatefile("${path.module}/templates/test_function.py", {
      agent_id       = aws_bedrockagent_agent.analytics_agent.agent_id
      agent_alias_id = aws_bedrockagent_agent_alias.analytics_agent_alias.agent_alias_id
    })
    filename = "index.py"
  }
}

# IAM role for test function
resource "aws_iam_role" "agent_test_role" {
  count = var.create_test_function ? 1 : 0
  name  = "${var.agent_name}-test-function-role"
  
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
  
  tags = var.tags
}

# IAM policy for test function
resource "aws_iam_role_policy_attachment" "agent_test_basic_execution" {
  count      = var.create_test_function ? 1 : 0
  role       = aws_iam_role.agent_test_role[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "agent_test_bedrock_policy" {
  count = var.create_test_function ? 1 : 0
  name  = "${var.agent_name}-test-bedrock-access"
  role  = aws_iam_role.agent_test_role[0].id
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "bedrock:InvokeAgent"
        ]
        Resource = [
          aws_bedrockagent_agent.analytics_agent.agent_arn,
          "${aws_bedrockagent_agent.analytics_agent.agent_arn}/*"
        ]
      }
    ]
  })
}