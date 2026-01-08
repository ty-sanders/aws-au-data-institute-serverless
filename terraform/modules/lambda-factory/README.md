# Lambda Factory Terraform Module

The Lambda Factory module implements an innovative Infrastructure as Code pattern that automatically discovers analytics scripts and creates corresponding containerized Lambda functions. This enables rapid development and deployment of data analytics functions without manual infrastructure provisioning.

## Features

- **Automatic Discovery**: Scans analytics directories for R and Python scripts
- **Dynamic Provisioning**: Creates Lambda functions, ECR repositories, and IAM roles automatically
- **Container Optimization**: Multi-stage Docker builds optimized for Lambda cold starts
- **Security**: Least-privilege IAM policies and encrypted container storage
- **Monitoring**: CloudWatch logs, metrics, and alarms for all functions
- **Integration Ready**: Pre-configured for S3 data lake, Bedrock AI, and Slack integration

## Architecture

### Lambda Factory Pattern

The Lambda Factory uses Terraform's `for_each` meta-argument to dynamically create infrastructure:

```hcl
locals {
  # Discover scripts automatically
  r_scripts = fileset("${var.analytics_path}/r", "*.R")
  python_scripts = fileset("${var.analytics_path}/python", "*.py")
  
  # Create unified function map
  all_functions = merge(
    { for script in local.r_scripts : ... },
    { for script in local.python_scripts : ... }
  )
}

# Create resources for each discovered function
resource "aws_lambda_function" "analytics_functions" {
  for_each = local.all_functions
  # Function configuration based on runtime
}
```

### Container Build System

Each runtime has optimized Dockerfiles:

- **Python**: Based on `public.ecr.aws/lambda/python:3.11` with Polars, boto3, and data processing libraries
- **R**: Based on `public.ecr.aws/lambda/provided:al2-x86_64` with Apache Arrow, dplyr, and AWS SDK

### Handler Wrapper System

Standardized handlers provide:
- AWS service integration (S3, Bedrock, Secrets Manager)
- Error handling and logging
- Result formatting and validation
- AI summarization integration
- Slack notification support

## Usage

### Basic Usage

```hcl
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  analytics_path   = "../analytics"
  data_lake_config = module.data_lake.data_lake_config
  
  tags = {
    Environment = "workshop"
    Project     = "data-analytics"
  }
}
```

### Advanced Configuration

```hcl
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  analytics_path         = "../analytics"
  function_name_prefix   = "production"
  data_lake_config      = module.data_lake.data_lake_config
  
  # Performance tuning
  lambda_memory_size    = 2048
  lambda_timeout        = 600
  log_retention_days    = 30
  
  # Integration features
  enable_bedrock_integration = true
  bedrock_agent_id          = module.bedrock_agent.agent_id
  enable_slack_integration  = true
  slack_webhook_secret_name = "production/slack-webhook"
  
  # Development features
  enable_function_urls = true
  enable_monitoring   = true
  
  # Custom environment variables
  additional_environment_variables = {
    ENVIRONMENT = "production"
    DEBUG_MODE  = "false"
  }
  
  tags = {
    Environment = "production"
    Project     = "data-analytics"
    CostCenter  = "engineering"
  }
}
```

## Analytics Function Development

### Python Function Template

```python
# analytics/python/sales_analysis.py
import polars as pl
from utils.data_utils import *

def handler(event, context):
    """Analyze sales data by region and time period."""
    
    # Load data from S3
    df = context.get_s3_data("raw/sample-dataset/")
    
    # Perform analysis
    results = df.group_by(["region", "category"]).agg([
        pl.col("amount").sum().alias("total_revenue"),
        pl.col("amount").count().alias("transaction_count"),
        pl.col("amount").mean().alias("avg_transaction")
    ])
    
    # Save results
    context.save_results(results, "sales-analysis/results.parquet")
    
    return results
```

### R Function Template

```r
# analytics/r/product_performance.R
library(dplyr)
library(arrow)
source("/var/task/utils/data_utils.R")

handler <- function(event, context) {
  # Load data from S3
  df <- context$get_s3_data("raw/sample-dataset/")
  
  # Perform analysis
  results <- df %>%
    group_by(category, region) %>%
    summarise(
      total_revenue = sum(amount, na.rm = TRUE),
      transaction_count = n(),
      avg_transaction = mean(amount, na.rm = TRUE),
      .groups = "drop"
    )
  
  # Save results
  context$save_results(results, "product-performance/results.parquet")
  
  return(results)
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| analytics_path | Path to analytics directory | `string` | `"../analytics"` | no |
| function_name_prefix | Prefix for Lambda function names | `string` | `"workshop"` | no |
| data_lake_config | Data lake configuration object | `object` | n/a | yes |
| aws_profile | AWS CLI profile for Docker operations | `string` | `"ros-sandbox"` | no |
| lambda_memory_size | Memory size for Lambda functions (MB) | `number` | `1024` | no |
| lambda_timeout | Timeout for Lambda functions (seconds) | `number` | `300` | no |
| log_retention_days | CloudWatch log retention period | `number` | `14` | no |
| enable_bedrock_integration | Enable Bedrock AI integration | `bool` | `true` | no |
| enable_slack_integration | Enable Slack integration | `bool` | `true` | no |
| enable_function_urls | Enable Lambda function URLs | `bool` | `true` | no |
| enable_monitoring | Enable CloudWatch monitoring | `bool` | `true` | no |

## Outputs

| Name | Description |
|------|-------------|
| function_names | Map of script names to Lambda function names |
| function_arns | Map of script names to Lambda function ARNs |
| function_urls | Map of script names to function URLs (if enabled) |
| lambda_role_arns | List of Lambda execution role ARNs |
| ecr_repository_urls | Map of script names to ECR repository URLs |
| discovered_functions | Details of all discovered analytics functions |
| test_commands | Commands for testing Lambda functions |

## Container Optimization

### Python Container Features

- **Base Image**: AWS Lambda Python 3.11 runtime
- **Dependencies**: Polars, PyArrow, boto3, pandas (compatibility)
- **Optimization**: Multi-stage build, dependency caching
- **Size**: ~200MB (optimized for cold starts)

### R Container Features

- **Base Image**: AWS Lambda provided runtime (AL2)
- **R Version**: 4.3.2 (compiled from source)
- **Dependencies**: Apache Arrow, dplyr, aws.s3, jsonlite
- **Optimization**: Compiled with optimizations, minimal dependencies
- **Size**: ~400MB (includes R runtime)

### Build Process

1. **Script Discovery**: Terraform scans analytics directories
2. **Image Building**: Docker builds container with script and dependencies
3. **ECR Push**: Images pushed to dedicated ECR repositories
4. **Lambda Deployment**: Functions created with container images
5. **Monitoring Setup**: CloudWatch logs and alarms configured

## Security

### IAM Permissions

Each Lambda function gets least-privilege permissions:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::data-bucket/raw/*",
        "arn:aws:s3:::data-bucket/processed/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject"
      ],
      "Resource": [
        "arn:aws:s3:::data-bucket/processed/*",
        "arn:aws:s3:::data-bucket/temp/*"
      ]
    }
  ]
}
```

### Container Security

- **Encrypted Storage**: ECR repositories use AES-256 encryption
- **Vulnerability Scanning**: Automatic scanning on image push
- **Minimal Attack Surface**: Only necessary dependencies included
- **No Root Access**: Containers run with non-root users

## Monitoring and Observability

### CloudWatch Integration

- **Logs**: Structured JSON logging with correlation IDs
- **Metrics**: Custom metrics for business logic
- **Alarms**: Error rate and duration monitoring
- **Dashboards**: Pre-configured monitoring dashboards

### Testing Commands

The module outputs testing commands for each function:

```bash
# AWS CLI invoke
aws lambda invoke --function-name workshop-python-sales-analysis --payload '{}' response.json

# Function URL (if enabled)
curl -X POST https://abc123.lambda-url.us-east-1.on.aws/

# Log tailing
aws logs tail /aws/lambda/workshop-python-sales-analysis --follow
```

## Development Workflow

### Adding New Functions

1. **Create Script**: Add `.py` or `.R` file to analytics directory
2. **Implement Handler**: Follow standard handler interface
3. **Deploy**: Run `terraform apply` to provision infrastructure
4. **Test**: Use provided test commands or function URLs
5. **Monitor**: Check CloudWatch logs and metrics

### Local Development

```bash
# Test Python function locally
cd analytics/python
python -c "
import sales_analysis
result = sales_analysis.handler({}, None)
print(result)
"

# Test R function locally
cd analytics/r
Rscript -e "
source('product_performance.R')
result <- handler(list(), list())
print(result)
"
```

### CI/CD Integration

The Lambda Factory integrates with CI/CD pipelines:

```yaml
# .github/workflows/deploy.yml
- name: Deploy Lambda Functions
  run: |
    cd terraform
    terraform init
    terraform plan
    terraform apply -auto-approve
```

## Troubleshooting

### Common Issues

1. **Container Build Failures**
   ```bash
   # Check Docker daemon
   docker info
   
   # Verify ECR login
   aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 123456789012.dkr.ecr.us-east-1.amazonaws.com
   ```

2. **Function Discovery Issues**
   ```bash
   # Verify analytics directory structure
   ls -la analytics/python/
   ls -la analytics/r/
   
   # Check Terraform plan
   terraform plan -target=module.lambda_factory
   ```

3. **Permission Errors**
   ```bash
   # Check IAM role policies
   aws iam get-role-policy --role-name workshop-python-sales-analysis-execution-role --policy-name lambda-s3-access
   
   # Test S3 access
   aws s3 ls s3://data-bucket/raw/ --profile ros-sandbox
   ```

### Debugging Commands

```bash
# Check function status
aws lambda get-function --function-name workshop-python-sales-analysis

# View recent logs
aws logs describe-log-groups --log-group-name-prefix /aws/lambda/workshop

# Test function execution
aws lambda invoke --function-name workshop-python-sales-analysis --payload '{"test": true}' response.json

# Check container image
docker pull 123456789012.dkr.ecr.us-east-1.amazonaws.com/workshop-python-sales-analysis:latest
docker run --rm -it 123456789012.dkr.ecr.us-east-1.amazonaws.com/workshop-python-sales-analysis:latest /bin/bash
```

## Performance Optimization

### Cold Start Optimization

- **Container Size**: Minimized through multi-stage builds
- **Dependency Loading**: Lazy loading of heavy libraries
- **Memory Allocation**: Tuned based on function requirements
- **Provisioned Concurrency**: Available for high-traffic functions

### Cost Optimization

- **Right-sizing**: Memory and timeout tuned per function
- **ECR Lifecycle**: Automatic cleanup of old images
- **Log Retention**: Configurable retention periods
- **Reserved Concurrency**: Prevents runaway costs

## Examples

See the `examples/` directory for complete usage examples:

- `examples/basic/` - Basic Lambda Factory setup
- `examples/with-monitoring/` - Advanced monitoring configuration
- `examples/multi-runtime/` - Mixed R and Python functions
- `examples/production/` - Production-ready configuration