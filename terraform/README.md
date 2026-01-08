# Terraform Infrastructure

This directory contains Infrastructure as Code (IaC) modules for the Data Lake Analytics Workshop, implementing the innovative "Lambda Factory" pattern for automated serverless function provisioning.

## Directory Structure

```
terraform/
├── modules/
│   ├── lambda-factory/     # Core Lambda Factory module
│   ├── data-lake/         # S3 data lake infrastructure
│   ├── bedrock-agent/     # AI agent configuration
│   └── slack-integration/ # Slack webhook integration
├── environments/
│   ├── dev/              # Development environment
│   ├── staging/          # Staging environment
│   └── prod/             # Production environment
├── main.tf               # Root module configuration
├── variables.tf          # Input variables
├── outputs.tf            # Output values
└── README.md            # This file
```

## Lambda Factory Pattern

The Lambda Factory is the core innovation of this workshop, automatically creating containerized Lambda functions from analytics scripts.

### How It Works

1. **Script Discovery**: Terraform scans analytics directories for `.py` and `.R` files
2. **Dynamic Resource Creation**: Uses `for_each` to create resources for each discovered script
3. **Container Building**: Automatically builds and pushes container images to ECR
4. **Function Deployment**: Creates Lambda functions with appropriate runtime configuration
5. **Permission Management**: Configures least-privilege IAM roles for each function

### Module Structure

```hcl
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  analytics_path = "../analytics"
  data_bucket_name = var.data_bucket_name
  bedrock_agent_id = module.bedrock_agent.agent_id
  slack_webhook_secret = var.slack_webhook_secret_name
  
  tags = var.common_tags
}
```

## Infrastructure Modules

### 1. Data Lake Module (`modules/data-lake/`)

Creates S3-based data lake infrastructure with:
- Partitioned storage structure
- Lifecycle policies for cost optimization
- IAM policies for Lambda access
- Sample dataset deployment

**Key Resources**:
- S3 bucket with versioning and encryption
- Bucket policies for secure access
- Lifecycle rules for data archival
- Sample data upload automation

### 2. Lambda Factory Module (`modules/lambda-factory/`)

Implements the core factory pattern with:
- Automatic script discovery
- ECR repository management
- Container image building
- Lambda function provisioning
- IAM role configuration

**Key Resources**:
- ECR repositories for container images
- Lambda functions with container images
- IAM roles with least-privilege permissions
- CloudWatch log groups for monitoring

### 3. Bedrock Agent Module (`modules/bedrock-agent/`)

Configures AI-powered result summarization:
- Bedrock agent deployment
- Claude 3 Haiku model configuration
- Agent instruction customization
- IAM permissions for Lambda integration

**Key Resources**:
- Bedrock agent configuration
- Agent instruction templates
- IAM roles for Bedrock access
- API Gateway integration (optional)

### 4. Slack Integration Module (`modules/slack-integration/`)

Enables collaborative result sharing:
- AWS Secrets Manager for webhook storage
- Lambda layer for Slack SDK
- Message formatting templates
- Error handling and retry logic

**Key Resources**:
- Secrets Manager secret for webhook URL
- Lambda layer with Slack dependencies
- SNS topics for notification routing
- CloudWatch alarms for monitoring

## Environment Configuration

### Development Environment (`environments/dev/`)

- Minimal resource allocation
- Relaxed security policies for testing
- Enhanced logging and debugging
- Cost-optimized configurations

### Staging Environment (`environments/staging/`)

- Production-like configuration
- Full security policies
- Performance testing setup
- Integration testing resources

### Production Environment (`environments/prod/`)

- High availability configuration
- Strict security policies
- Performance optimization
- Comprehensive monitoring

## Deployment Instructions

### Prerequisites

- AWS CLI configured with `ros-sandbox` profile
- Terraform >= 1.0 installed
- Docker Desktop running
- Appropriate AWS permissions

### Initial Deployment

1. **Initialize Terraform**
   ```bash
   cd terraform
   terraform init
   ```

2. **Review Configuration**
   ```bash
   terraform plan
   ```

3. **Deploy Infrastructure**
   ```bash
   terraform apply
   ```

### Adding New Analytics Functions

The Lambda Factory automatically detects new functions:

1. Add `.py` or `.R` file to `analytics/` directory
2. Run `terraform plan` to see new resources
3. Run `terraform apply` to deploy new function

### Environment Management

Deploy to specific environments:

```bash
cd terraform/environments/dev
terraform init
terraform plan
terraform apply
```

## Configuration Variables

### Required Variables

- `aws_profile`: AWS CLI profile name (default: "ros-sandbox")
- `region`: AWS region for deployment (default: "us-east-1")
- `data_bucket_name`: S3 bucket name for data lake
- `slack_webhook_secret_name`: Secrets Manager secret name

### Optional Variables

- `lambda_memory`: Memory allocation for functions (default: 1024MB)
- `lambda_timeout`: Timeout for function execution (default: 300s)
- `enable_bedrock`: Enable AI summarization (default: true)
- `enable_slack`: Enable Slack integration (default: true)

## Monitoring and Observability

### CloudWatch Integration

- Function execution metrics
- Error rate monitoring
- Cost tracking and alerts
- Performance optimization insights

### Terraform State Management

- Remote state storage in S3
- State locking with DynamoDB
- Backup and recovery procedures
- Multi-environment state isolation

## Security Best Practices

### IAM Configuration

- Least-privilege access policies
- Function-specific IAM roles
- Cross-service permission boundaries
- Regular permission auditing

### Secrets Management

- AWS Secrets Manager integration
- Automatic secret rotation
- Encrypted storage and transmission
- Access logging and monitoring

## Troubleshooting

### Common Issues

1. **Permission Denied Errors**
   - Verify AWS CLI profile configuration
   - Check IAM permissions for Terraform execution
   - Review resource-specific IAM policies

2. **Container Build Failures**
   - Ensure Docker Desktop is running
   - Check ECR repository permissions
   - Review Dockerfile syntax and dependencies

3. **Function Deployment Issues**
   - Verify container image availability in ECR
   - Check Lambda function configuration
   - Review CloudWatch logs for execution errors

### Debugging Commands

```bash
# Check Terraform state
terraform show

# Validate configuration
terraform validate

# Plan with detailed output
terraform plan -detailed-exitcode

# Apply with auto-approval (use carefully)
terraform apply -auto-approve

# Destroy resources (development only)
terraform destroy
```

## Cost Optimization

- Use appropriate Lambda memory allocation
- Implement S3 lifecycle policies
- Monitor and optimize container image sizes
- Set up billing alerts and cost monitoring

## Contributing

When adding new Terraform modules:

1. Follow consistent naming conventions
2. Include comprehensive variable descriptions
3. Add appropriate output values
4. Document module usage examples
5. Include security considerations