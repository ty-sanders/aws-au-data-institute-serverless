# Data Lake Analytics Workshop - Setup Guide

## Overview

This workshop demonstrates serverless data analytics using AWS Lambda, S3, Bedrock AI, and Slack integration. Participants will learn to build containerized analytics functions using R and Python with modern data processing libraries.

## Prerequisites

### Required Software
- **AWS CLI** (v2.0+) - [Installation Guide](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html)
- **Terraform** (v1.6.0+) - [Installation Guide](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli)
- **Docker** (v20.0+) - [Installation Guide](https://docs.docker.com/get-docker/)
- **Git** - [Installation Guide](https://git-scm.com/book/en/v2/Getting-Started-Installing-Git)

### Optional Software (for local development)
- **Python** (3.11+) with pip
- **R** (4.3+) with required packages
- **VS Code** or preferred IDE

### AWS Account Requirements
- AWS account with appropriate permissions
- AWS CLI configured with credentials
- Access to the following AWS services:
  - Lambda
  - S3
  - ECR
  - Bedrock (Claude 3 Haiku model)
  - Secrets Manager
  - CloudWatch
  - IAM

## Quick Start

### 1. Clone the Repository
```bash
git clone <repository-url>
cd data-lake-analytics-workshop
```

### 2. Configure AWS Profile
```bash
# Configure AWS CLI with your credentials
aws configure --profile ros-sandbox
# Enter your AWS Access Key ID, Secret Access Key, and region (us-east-1)

# Verify configuration
aws sts get-caller-identity --profile ros-sandbox
```

### 3. Generate Sample Data
```bash
# Install Python dependencies
pip install -r scripts/requirements.txt

# Generate sample e-commerce dataset
python scripts/generate_sample_data.py \
  --output-dir data/sample-dataset \
  --transactions-per-partition 5000
```

### 4. Deploy Infrastructure
```bash
cd terraform

# Initialize Terraform
terraform init

# Review the deployment plan
terraform plan

# Deploy infrastructure
terraform apply
```

### 5. Test the Deployment
```bash
# Get function names from Terraform output
terraform output lambda_function_names

# Test a Python function
aws lambda invoke \
  --function-name workshop-python-sales-analysis \
  --payload '{"test": true}' \
  --profile ros-sandbox \
  response.json

# View the response
cat response.json
```

## Architecture Overview

### Core Components

1. **Lambda Factory Pattern**
   - Automatically discovers analytics scripts
   - Creates containerized Lambda functions
   - Manages ECR repositories and IAM roles

2. **Data Lake (S3)**
   - Partitioned parquet storage
   - Lifecycle policies for cost optimization
   - Security policies for data access

3. **Analytics Functions**
   - Python functions using Polars
   - R functions using Apache Arrow
   - Standardized handler interfaces

4. **AI Integration (Bedrock)**
   - Claude 3 Haiku model for result summarization
   - Automated insights generation

5. **Slack Integration**
   - Real-time result notifications
   - Performance metrics reporting

### Data Flow

```
Sample Data → S3 Data Lake → Lambda Functions → AI Summary → Slack Notification
                ↓
            CloudWatch Monitoring
```

## Configuration

### Environment Variables

The following environment variables are automatically configured:

| Variable | Description | Example |
|----------|-------------|---------|
| `DATA_BUCKET_NAME` | S3 bucket for data lake | `workshop-data-lake-bucket` |
| `BEDROCK_AGENT_ID` | Bedrock agent identifier | `ABCD1234` |
| `SLACK_WEBHOOK_SECRET` | Secrets Manager secret name | `workshop/slack-webhook-url` |
| `LOG_LEVEL` | Logging verbosity | `INFO` |

### Terraform Variables

Key variables in `terraform/variables.tf`:

```hcl
# AWS Configuration
aws_profile = "ros-sandbox"
aws_region  = "us-east-1"

# Workshop Configuration
workshop_name = "data-lake-analytics"
environment   = "dev"

# Performance Settings
lambda_memory_size = 1024
lambda_timeout     = 300

# Feature Flags
enable_bedrock_integration = true
enable_slack_integration   = true
enable_monitoring         = true
```

## Security Configuration

### Secrets Management

1. **Slack Webhook URL**
   ```bash
   # Store Slack webhook URL in Secrets Manager
   aws secretsmanager create-secret \
     --name "workshop/slack-webhook-url" \
     --description "Slack webhook URL for workshop notifications" \
     --secret-string "https://hooks.slack.com/services/YOUR/WEBHOOK/URL" \
     --profile ros-sandbox
   ```

2. **AWS Credentials**
   - Never commit AWS credentials to version control
   - Use IAM roles and policies for least-privilege access
   - Rotate credentials regularly

### IAM Policies

The workshop implements least-privilege IAM policies:

- **Lambda Execution Roles**: Minimal permissions for S3, Bedrock, and Secrets Manager
- **S3 Bucket Policies**: Restricted access to specific prefixes
- **Bedrock Permissions**: Limited to specific models and agents

## Monitoring and Observability

### CloudWatch Dashboards

The deployment creates a performance dashboard with:
- Function execution times
- Memory utilization
- Error rates
- Cold start metrics

Access: AWS Console → CloudWatch → Dashboards → `workshop-performance-dashboard`

### Alarms

Automatic alarms for:
- High error rates (>5 errors in 5 minutes)
- Long execution times (>80% of timeout)
- Frequent cold starts

### Logs

Function logs are available in CloudWatch:
```bash
# Tail logs for a specific function
aws logs tail /aws/lambda/workshop-python-sales-analysis \
  --follow \
  --profile ros-sandbox
```

## Troubleshooting

### Common Issues

1. **Docker Build Failures**
   ```bash
   # Check Docker daemon is running
   docker info
   
   # Login to ECR manually
   aws ecr get-login-password --region us-east-1 --profile ros-sandbox | \
     docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com
   ```

2. **Terraform Apply Errors**
   ```bash
   # Check AWS credentials
   aws sts get-caller-identity --profile ros-sandbox
   
   # Verify required permissions
   aws iam get-user --profile ros-sandbox
   ```

3. **Lambda Function Errors**
   ```bash
   # Check function logs
   aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/workshop" --profile ros-sandbox
   
   # Test function locally (if using SAM)
   sam local invoke WorkshopPythonSalesAnalysis --event test-event.json
   ```

4. **Permission Denied Errors**
   - Verify IAM policies are correctly applied
   - Check S3 bucket policies
   - Ensure Bedrock model access is enabled

### Performance Optimization

1. **Cold Start Reduction**
   - Functions use multi-stage Docker builds
   - Pre-compiled dependencies
   - Provisioned concurrency (optional)

2. **Memory Optimization**
   - Monitor memory utilization in CloudWatch
   - Adjust `lambda_memory_size` in Terraform variables
   - Use performance metrics to right-size functions

3. **Cost Optimization**
   - S3 lifecycle policies automatically archive old data
   - ECR lifecycle policies clean up old images
   - CloudWatch log retention limits storage costs

## Workshop Exercises

### Exercise 1: Explore the Data
1. Navigate to S3 console and examine the sample dataset
2. Download a parquet file and inspect its structure
3. Understand the partitioning scheme (year/region)

### Exercise 2: Run Analytics Functions
1. Invoke the sales analysis function
2. Examine the results and AI summary
3. Check Slack notifications (if configured)

### Exercise 3: Create Custom Analytics
1. Add a new Python or R script to the analytics directory
2. Redeploy infrastructure to create new Lambda function
3. Test your custom analytics function

### Exercise 4: Monitor Performance
1. Access the CloudWatch dashboard
2. Generate load to trigger performance metrics
3. Analyze cold start patterns and optimization opportunities

## Next Steps

After completing the workshop:

1. **Extend Analytics**: Add more sophisticated data processing functions
2. **Scale Up**: Increase data volume and test performance
3. **Add Features**: Implement additional integrations (SNS, SQS, etc.)
4. **Production Ready**: Add comprehensive testing and CI/CD pipelines

## Support

For questions or issues:
1. Check the troubleshooting section above
2. Review CloudWatch logs for error details
3. Consult AWS documentation for service-specific issues
4. Open an issue in the workshop repository

## Cleanup

To avoid ongoing AWS charges:

```bash
cd terraform
terraform destroy
```

This will remove all created resources except:
- S3 bucket contents (delete manually if needed)
- CloudWatch logs (will expire based on retention settings)
- Secrets Manager secrets (delete manually if needed)