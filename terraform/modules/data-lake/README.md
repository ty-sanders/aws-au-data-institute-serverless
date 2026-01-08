# Data Lake Terraform Module

This module creates a secure, cost-optimized S3-based data lake for the Analytics Workshop with proper permissions, lifecycle policies, and integration capabilities.

## Features

- **Secure S3 Bucket**: Encrypted storage with public access blocked
- **Lifecycle Management**: Automatic transition to cost-effective storage classes
- **Lambda Integration**: Pre-configured IAM policies for Lambda function access
- **Sample Data Upload**: Optional automatic upload of workshop sample data
- **Monitoring Ready**: CloudWatch logging and notification support
- **Partition Support**: Optimized for partitioned data storage patterns

## Usage

### Basic Usage

```hcl
module "data_lake" {
  source = "./modules/data-lake"

  bucket_name       = "my-workshop-data-lake"
  lambda_role_arns  = [module.lambda_factory.lambda_role_arns]
  
  tags = {
    Environment = "workshop"
    Project     = "data-analytics"
  }
}
```

### Advanced Usage with Sample Data

```hcl
module "data_lake" {
  source = "./modules/data-lake"

  bucket_name         = "advanced-data-lake"
  lambda_role_arns    = [module.lambda_factory.lambda_role_arns]
  upload_sample_data  = true
  sample_data_path    = "../data/sample-dataset"
  
  enable_access_logging   = true
  enable_lambda_triggers  = true
  
  lambda_trigger_configs = [
    {
      function_arn  = module.lambda_factory.function_arns["data_processor"]
      events        = ["s3:ObjectCreated:*"]
      filter_prefix = "raw/"
      filter_suffix = ".parquet"
    }
  ]

  lifecycle_rules = {
    intelligent_tiering_days = 7
    glacier_transition_days  = 30
    version_expiration_days  = 14
  }

  tags = {
    Environment = "production"
    Project     = "data-analytics"
    CostCenter  = "engineering"
  }
}
```

## Architecture

### Storage Structure

The module creates a structured data lake with the following organization:

```
s3://bucket-name/
├── raw/                    # Raw data ingestion
│   ├── sample-dataset/     # Workshop sample data
│   │   ├── year=2023/
│   │   │   ├── region=us-east/
│   │   │   └── region=us-west/
│   │   └── year=2024/
│   └── external-data/      # External data sources
├── processed/              # Processed/transformed data
│   ├── aggregations/
│   └── analytics-results/
└── temp/                   # Temporary processing data
    └── lambda-scratch/
```

### Security Model

- **Encryption**: AES-256 server-side encryption enabled by default
- **Access Control**: IAM-based access with least-privilege principles
- **Public Access**: Completely blocked for security
- **Versioning**: Enabled for data protection and recovery
- **Lifecycle**: Automatic cleanup of old versions and temporary data

### Cost Optimization

- **Intelligent Tiering**: Automatic transition after 30 days (configurable)
- **Glacier Storage**: Long-term archival after 90 days (configurable)
- **Version Cleanup**: Automatic deletion of old versions after 30 days
- **Temp Data Cleanup**: Automatic cleanup of temporary data after 7 days
- **Incomplete Upload Cleanup**: Automatic cleanup of failed uploads after 7 days

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| bucket_name | Base name for the S3 data lake bucket | `string` | `"workshop-data-lake"` | no |
| lambda_role_arns | List of Lambda execution role ARNs | `list(string)` | `[]` | no |
| enable_access_logging | Enable CloudWatch logging for S3 access | `bool` | `false` | no |
| enable_lambda_triggers | Enable S3 event notifications | `bool` | `false` | no |
| lambda_trigger_configs | Configuration for Lambda triggers | `list(object)` | `[]` | no |
| upload_sample_data | Upload sample data during deployment | `bool` | `false` | no |
| sample_data_path | Local path to sample data directory | `string` | `""` | no |
| lifecycle_rules | Custom lifecycle rules | `object` | `{}` | no |
| encryption_configuration | S3 encryption configuration | `object` | `{}` | no |
| tags | Tags to apply to all resources | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| bucket_name | Name of the created S3 bucket |
| bucket_arn | ARN of the created S3 bucket |
| bucket_id | ID of the created S3 bucket |
| data_lake_config | Complete configuration summary |
| lambda_environment_variables | Environment variables for Lambda functions |
| s3_paths | Common S3 paths for data access |

## Integration with Lambda Factory

This module is designed to work seamlessly with the Lambda Factory module:

```hcl
# Create data lake
module "data_lake" {
  source = "./modules/data-lake"
  
  bucket_name = "workshop-data-lake"
  tags        = local.common_tags
}

# Create Lambda functions with data lake access
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  data_lake_config = module.data_lake.data_lake_config
  
  depends_on = [module.data_lake]
}

# Update data lake with Lambda role ARNs
module "data_lake_permissions" {
  source = "./modules/data-lake"
  
  bucket_name      = module.data_lake.bucket_name
  lambda_role_arns = module.lambda_factory.lambda_role_arns
  
  depends_on = [module.lambda_factory]
}
```

## Sample Data Management

### Uploading Sample Data

The module can automatically upload sample data during deployment:

```hcl
module "data_lake" {
  source = "./modules/data-lake"
  
  upload_sample_data = true
  sample_data_path   = "../data/sample-dataset"
}
```

### Sample Data Structure

Sample data should be organized with Hive-style partitioning:

```
sample-dataset/
├── year=2023/
│   ├── region=us-east/
│   │   └── data.parquet
│   └── region=us-west/
│       └── data.parquet
└── year=2024/
    ├── region=us-east/
    │   └── data.parquet
    └── region=us-west/
        └── data.parquet
```

## Monitoring and Observability

### CloudWatch Integration

Enable CloudWatch logging for S3 access patterns:

```hcl
module "data_lake" {
  source = "./modules/data-lake"
  
  enable_access_logging = true
}
```

### S3 Event Notifications

Configure automatic Lambda triggers for data processing:

```hcl
module "data_lake" {
  source = "./modules/data-lake"
  
  enable_lambda_triggers = true
  lambda_trigger_configs = [
    {
      function_arn  = aws_lambda_function.processor.arn
      events        = ["s3:ObjectCreated:*"]
      filter_prefix = "raw/"
      filter_suffix = ".parquet"
    }
  ]
}
```

## Security Considerations

### IAM Permissions

The module creates least-privilege IAM policies:

- **Read Access**: Lambda functions can read from `raw/` and `processed/` prefixes
- **Write Access**: Lambda functions can write only to `processed/` and `temp/` prefixes
- **List Access**: Lambda functions can list bucket contents with prefix restrictions

### Encryption

- **At Rest**: AES-256 server-side encryption (default) or KMS encryption (configurable)
- **In Transit**: HTTPS enforced for all API calls
- **Key Management**: AWS-managed keys (default) or customer-managed KMS keys

### Access Control

- **Public Access**: Completely blocked via S3 Public Access Block
- **Cross-Account**: No cross-account access by default
- **VPC Endpoints**: Compatible with VPC endpoints for private access

## Cost Management

### Storage Classes

- **Standard**: Active data (first 30 days)
- **Intelligent Tiering**: Automatically optimized storage (30-90 days)
- **Glacier**: Long-term archival (90+ days)

### Lifecycle Policies

- **Version Management**: Old versions deleted after 30 days
- **Incomplete Uploads**: Cleaned up after 7 days
- **Temporary Data**: Cleaned up after 7 days

### Cost Monitoring

Set up billing alerts and cost monitoring:

```hcl
resource "aws_budgets_budget" "data_lake_cost" {
  name         = "data-lake-monthly-budget"
  budget_type  = "COST"
  limit_amount = "50"
  limit_unit   = "USD"
  time_unit    = "MONTHLY"
  
  cost_filters = {
    Service = ["Amazon Simple Storage Service"]
  }
}
```

## Troubleshooting

### Common Issues

1. **Permission Denied**
   - Verify Lambda role ARNs are correctly specified
   - Check bucket policy is applied after public access block

2. **Sample Data Upload Fails**
   - Verify sample data path exists and contains parquet files
   - Check file permissions and Terraform execution permissions

3. **High Costs**
   - Review lifecycle policies and adjust transition periods
   - Monitor storage class distribution in S3 console

### Debugging Commands

```bash
# Check bucket policy
aws s3api get-bucket-policy --bucket <bucket-name>

# List bucket contents
aws s3 ls s3://<bucket-name>/ --recursive

# Check lifecycle configuration
aws s3api get-bucket-lifecycle-configuration --bucket <bucket-name>

# Monitor costs
aws ce get-cost-and-usage --time-period Start=2024-01-01,End=2024-01-31 --granularity MONTHLY --metrics BlendedCost --group-by Type=DIMENSION,Key=SERVICE
```

## Examples

See the `examples/` directory for complete usage examples:

- `examples/basic/` - Basic data lake setup
- `examples/with-sample-data/` - Data lake with sample data upload
- `examples/production/` - Production-ready configuration with monitoring
- `examples/multi-environment/` - Multi-environment setup with different configurations