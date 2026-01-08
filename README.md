# Data Lake Analytics Workshop

A comprehensive serverless data analytics workshop demonstrating modern cloud-native data processing using AWS Lambda, S3, Bedrock AI, and Slack integration. This workshop showcases the innovative **Lambda Factory** pattern for automatic infrastructure provisioning based on analytics code.

## 🎯 Workshop Overview

This workshop teaches participants how to build scalable, serverless data analytics solutions using:

- **AWS Lambda** with containerized R and Python runtimes
- **S3 Data Lake** with partitioned parquet storage
- **Bedrock AI** for intelligent result summarization
- **Slack Integration** for real-time notifications
- **Infrastructure as Code** with Terraform
- **Performance Optimization** and monitoring

### Key Innovation: Lambda Factory Pattern

The workshop introduces the **Lambda Factory** - a Terraform pattern that automatically discovers analytics scripts and provisions corresponding infrastructure:

```
Analytics Scripts → Automatic Discovery → Container Images → Lambda Functions
     ↓                      ↓                    ↓              ↓
Python/R Files → Terraform fileset() → ECR Repositories → Serverless Functions
```

## 🚀 Quick Start

### Prerequisites

- AWS CLI configured with appropriate permissions
- Terraform 1.6.0+
- Docker 20.0+
- Python 3.11+ (optional, for local development)
- R 4.3+ (optional, for local development)

### 1. Clone and Setup

```bash
git clone <repository-url>
cd data-lake-analytics-workshop

# Configure AWS credentials
aws configure --profile ros-sandbox
```

### 2. Generate Sample Data

```bash
pip install -r scripts/requirements.txt
python scripts/generate_sample_data.py --output-dir data/sample-dataset
```

### 3. Deploy Infrastructure

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 4. Validate Deployment

```bash
# Run comprehensive validation
python scripts/final_checkpoint.py

# Run integration tests
python scripts/integration_test.py

# Validate deployment
bash scripts/validate_deployment.sh
```

### 5. Test Analytics Functions

```bash
# Get function names
terraform output lambda_function_names

# Test a function
aws lambda invoke \
  --function-name workshop-python-sales-analysis \
  --payload '{}' \
  response.json
```

## 📁 Project Structure

```
├── analytics/                    # Analytics functions
│   ├── python/                  # Python analytics (Polars)
│   │   ├── sales_analysis.py
│   │   └── customer_segmentation.py
│   └── r/                       # R analytics (Apache Arrow)
│       ├── product_performance.R
│       └── time_series_forecast.R
├── terraform/                   # Infrastructure as Code
│   ├── main.tf                 # Main configuration
│   ├── variables.tf            # Input variables
│   ├── outputs.tf              # Output values
│   └── modules/                # Terraform modules
│       ├── data-lake/          # S3 data lake
│       ├── lambda-factory/     # Lambda Factory pattern
│       ├── bedrock-agent/      # AI integration
│       └── slack-integration/  # Slack notifications
├── scripts/                    # Utility scripts
│   ├── generate_sample_data.py # Sample data generation
│   ├── integration_test.py     # Integration testing
│   ├── validate_deployment.sh  # Deployment validation
│   └── final_checkpoint.py     # Final validation
├── docs/                       # Documentation
│   ├── WORKSHOP_SETUP.md       # Setup instructions
│   └── TROUBLESHOOTING.md      # Troubleshooting guide
├── secrets/                    # Secrets templates
│   └── templates/              # Secret templates
└── .github/workflows/          # CI/CD pipelines
    └── deploy-infrastructure.yml
```

## 🏗️ Architecture

### System Components

1. **Data Lake (S3)**
   - Partitioned parquet storage (year/region)
   - Lifecycle policies for cost optimization
   - Security policies for controlled access

2. **Lambda Factory**
   - Automatic script discovery using Terraform
   - Dynamic infrastructure provisioning
   - Multi-runtime container support (Python/R)
   - Performance optimizations and monitoring

3. **Analytics Functions**
   - Python functions using Polars for fast data processing
   - R functions using Apache Arrow for statistical analysis
   - Standardized handler interfaces
   - Built-in performance monitoring

4. **AI Integration (Bedrock)**
   - Claude 3 Haiku model for result summarization
   - Automated insights generation
   - Context-aware analysis

5. **Slack Integration**
   - Real-time result notifications
   - Performance metrics reporting
   - Error alerting

### Data Flow

```
Sample Data → S3 Data Lake → Lambda Functions → AI Summary → Slack Notification
                ↓
            CloudWatch Monitoring
```

## 🔧 Configuration

### Environment Variables

Key configuration options in `terraform/variables.tf`:

```hcl
# AWS Configuration
aws_profile = "ros-sandbox"
aws_region  = "us-east-1"

# Workshop Settings
project_name = "data-lake-analytics"
environment  = "dev"

# Performance Tuning
lambda_memory_size = 1024
lambda_timeout     = 300

# Feature Flags
enable_bedrock_integration = true
enable_slack_integration   = true
enable_monitoring         = true
```

### Secrets Management

Configure Slack webhook in AWS Secrets Manager:

```bash
aws secretsmanager create-secret \
  --name "workshop/slack-webhook-url" \
  --secret-string "https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
```

## 📊 Monitoring and Observability

### CloudWatch Integration

- **Dashboards**: Real-time performance metrics
- **Alarms**: Error rate and duration monitoring
- **Logs**: Structured JSON logging with correlation IDs
- **Custom Metrics**: Business logic and performance metrics

### Performance Features

- **Cold Start Optimization**: Multi-stage Docker builds, pre-compiled dependencies
- **Memory Monitoring**: Automatic utilization tracking and right-sizing recommendations
- **Container Caching**: Docker layer caching for faster builds
- **Provisioned Concurrency**: Optional ultra-low latency mode

## 🔒 Security

### Security Features

- **Least-Privilege IAM**: Minimal permissions with conditional access
- **Encrypted Storage**: ECR repositories and S3 buckets use encryption
- **Vulnerability Scanning**: Automatic container image scanning
- **Secrets Management**: AWS Secrets Manager integration
- **CI/CD Security**: Automated security scanning in GitHub Actions

### Security Validation

The workshop includes comprehensive security validation:

```bash
# Run security checks
python scripts/final_checkpoint.py --verbose

# Check for hardcoded secrets
grep -r -i --include="*.py" --include="*.R" "password\|secret\|key" .
```

## 🧪 Testing

### Test Suite

1. **Unit Tests**: Individual component testing
2. **Integration Tests**: End-to-end workflow validation
3. **Performance Tests**: Cold start and execution time monitoring
4. **Security Tests**: Vulnerability and configuration scanning

### Running Tests

```bash
# Full test suite
python scripts/final_checkpoint.py

# Integration tests only
python scripts/integration_test.py

# Deployment validation
bash scripts/validate_deployment.sh
```

## 📚 Workshop Exercises

### Exercise 1: Explore the Architecture
- Navigate AWS Console to examine created resources
- Understand the Lambda Factory pattern
- Review container images in ECR

### Exercise 2: Run Analytics Functions
- Execute Python sales analysis function
- Run R product performance analysis
- Examine AI summaries and Slack notifications

### Exercise 3: Create Custom Analytics
- Add new Python or R analytics script
- Deploy using Terraform
- Test your custom function

### Exercise 4: Performance Optimization
- Monitor CloudWatch metrics
- Analyze cold start patterns
- Optimize memory allocation

### Exercise 5: Advanced Integration
- Implement custom Bedrock prompts
- Add new Slack notification formats
- Create custom monitoring dashboards

## 🛠️ Development

### Adding New Analytics Functions

1. **Create Script**: Add `.py` or `.R` file to analytics directory
2. **Implement Handler**: Follow standard interface
3. **Deploy**: Run `terraform apply`
4. **Test**: Use provided test commands

### Python Function Template

```python
import polars as pl

def handler(event, analytics_handler):
    """Your analytics function."""
    # Load data
    df = analytics_handler.get_s3_data("raw/dataset/")
    
    # Process data
    result = df.group_by("category").agg(pl.sum("amount"))
    
    # Save results (optional)
    analytics_handler.save_results(result, "output/results.parquet")
    
    return result
```

### R Function Template

```r
library(arrow)
library(dplyr)

handler <- function(event, context) {
  # Load data
  df <- read_parquet("s3://bucket/raw/dataset/")
  
  # Process data
  result <- df %>%
    group_by(category) %>%
    summarise(total = sum(amount))
  
  return(result)
}
```

## 🚨 Troubleshooting

### Common Issues

1. **Docker Build Failures**: Check Docker daemon and ECR login
2. **Terraform Errors**: Verify AWS credentials and permissions
3. **Lambda Timeouts**: Increase memory or timeout settings
4. **Permission Errors**: Review IAM policies and resource tags

### Debug Commands

```bash
# Check function logs
aws logs tail /aws/lambda/workshop-python-sales-analysis --follow

# Test function locally
docker run --rm -p 9000:8080 <ecr-repo-url>:latest

# Validate Terraform
terraform validate && terraform plan
```

### Getting Help

- 📖 **Setup Guide**: [docs/WORKSHOP_SETUP.md](docs/WORKSHOP_SETUP.md)
- 🔧 **Troubleshooting**: [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md)
- 🏗️ **Module Docs**: [terraform/modules/*/README.md](terraform/modules/)
- 🐛 **Issues**: Create GitHub issue with error details

## 🧹 Cleanup

To avoid ongoing AWS charges:

```bash
cd terraform
terraform destroy
```

**Note**: This removes all resources except:
- S3 bucket contents (delete manually if needed)
- CloudWatch logs (expire based on retention settings)
- Secrets Manager secrets (delete manually if needed)

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run the full test suite
6. Submit a pull request

### Development Guidelines

- Follow existing code style and patterns
- Add comprehensive documentation
- Include tests for new features
- Update relevant README files
- Ensure security best practices

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- AWS for providing excellent serverless services
- Terraform for Infrastructure as Code capabilities
- Polars and Apache Arrow for high-performance data processing
- The open-source community for inspiration and tools

---

**Ready to build serverless data analytics at scale? Let's get started! 🚀**