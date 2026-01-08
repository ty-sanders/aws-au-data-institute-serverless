# Design Document: Data Lake Analytics Workshop

## Overview

The Data Lake Analytics Workshop is a comprehensive educational platform that demonstrates modern serverless data analytics using containerized AWS Lambda functions. The system provides hands-on experience with R (Apache Arrow) and Python (Polars) for querying partitioned parquet data in S3, enhanced with AI-powered result summarization via Amazon Bedrock and collaborative sharing through Slack integration.

The architecture emphasizes Infrastructure as Code (IaC) principles, automated deployment pipelines, and educational clarity. A key innovation is the "Lambda Factory" pattern that automatically provisions infrastructure for new analytics scripts, enabling rapid experimentation and learning.

## Architecture

### High-Level Architecture

```mermaid
graph TB
    subgraph "Development Environment"
        A[Analytics Scripts] --> B[GitHub Repository]
        B --> C[GitHub Actions]
    end
    
    subgraph "AWS Infrastructure"
        C --> D[Terraform Deployment]
        D --> E[Lambda Factory]
        E --> F[R Lambda Functions]
        E --> G[Python Lambda Functions]
        
        H[S3 Data Lake] --> F
        H --> G
        
        F --> I[Bedrock Agent]
        G --> I
        
        I --> J[Slack Integration]
    end
    
    subgraph "Data Flow"
        K[Partitioned Parquet Files] --> H
        F --> L[Apache Arrow Processing]
        G --> M[Polars Processing]
        L --> N[DataFrame Results]
        M --> N
        N --> I
        I --> O[AI Summaries]
        O --> J
    end
```

### Component Architecture

The system follows a modular, event-driven architecture with clear separation of concerns:

1. **Analytics Layer**: Containerized Lambda functions for data processing
2. **Infrastructure Layer**: Terraform modules for automated provisioning
3. **Data Layer**: S3-based data lake with partitioned storage
4. **AI Layer**: Bedrock agent for intelligent result analysis
5. **Integration Layer**: Slack webhooks for collaborative sharing
6. **Deployment Layer**: GitHub Actions for CI/CD automation

## Components and Interfaces

### 1. Analytics Functions Container Architecture

**R Analytics Functions**
- **Base Image**: `public.ecr.aws/lambda/provided:al2-x86_64`
- **Runtime**: R 4.3+ with Apache Arrow integration
- **Dependencies**: arrow, dplyr, jsonlite, aws.s3
- **Handler Pattern**: `handler.R` with standardized entry point
- **Memory**: 1024MB (configurable per function)
- **Timeout**: 300 seconds

**Python Analytics Functions**
- **Base Image**: `public.ecr.aws/lambda/python:3.11`
- **Runtime**: Python 3.11 with Polars integration
- **Dependencies**: polars, boto3, pandas (compatibility), pyarrow
- **Handler Pattern**: `handler.py` with standardized entry point
- **Memory**: 1024MB (configurable per function)
- **Timeout**: 300 seconds

**Container Optimization Strategy**:
- Multi-stage builds to minimize image size
- Dependency caching layers for faster rebuilds
- Runtime-specific optimizations for cold start performance
- Shared base layers between similar functions

### 2. Lambda Factory Infrastructure Pattern

The Lambda Factory uses Terraform's `for_each` meta-argument to dynamically create infrastructure based on discovered script files:

```hcl
# Pseudo-code for Lambda Factory pattern
locals {
  r_scripts = fileset("${path.module}/../analytics/r", "*.R")
  python_scripts = fileset("${path.module}/../analytics/python", "*.py")
  
  all_functions = merge(
    { for script in local.r_scripts : script => {
      runtime = "r"
      handler = "handler"
      source_path = "../analytics/r/${script}"
    }},
    { for script in local.python_scripts : script => {
      runtime = "python"
      handler = "handler.main"
      source_path = "../analytics/python/${script}"
    }}
  )
}

resource "aws_lambda_function" "analytics_functions" {
  for_each = local.all_functions
  # Function configuration based on runtime type
}
```

**Factory Components**:
- **Script Discovery**: Automatic detection of new analytics files
- **Container Building**: ECR repository management and image building
- **IAM Role Management**: Least-privilege permissions per function
- **Environment Configuration**: Runtime-specific environment variables
- **Monitoring Setup**: CloudWatch logs and metrics configuration

### 3. S3 Data Lake Design

**Bucket Structure**:
```
workshop-data-lake/
├── raw/
│   └── sample-dataset/
│       ├── year=2023/
│       │   ├── region=us-east/
│       │   │   └── data.parquet
│       │   └── region=us-west/
│       │       └── data.parquet
│       └── year=2024/
│           ├── region=us-east/
│           └── region=us-west/
└── processed/
    └── analytics-results/
```

**Partitioning Strategy**:
- **Primary Partition**: Year (temporal partitioning for time-series analysis)
- **Secondary Partition**: Geographic region (enables regional analysis)
- **File Format**: Parquet with Snappy compression
- **Schema Evolution**: Backward-compatible schema changes supported

**Sample Dataset**:
- **Source**: Synthetic e-commerce transaction data
- **Size**: ~100MB across multiple partitions
- **Schema**: timestamp, customer_id, product_id, amount, region, category
- **Use Cases**: Aggregations, time-series analysis, geographic comparisons

### 4. Bedrock Agent Configuration

**Agent Architecture**:
- **Foundation Model**: Claude 3 Haiku (cost-effective for summarization)
- **Agent Role**: Data analysis and insight generation
- **Input Format**: JSON-serialized DataFrame metadata and sample rows
- **Output Format**: Structured markdown summaries with key insights

**Agent Instructions**:
```
You are a data analysis assistant. When provided with DataFrame results from analytics queries, you should:
1. Analyze the data structure and content patterns
2. Identify key statistical insights and trends
3. Highlight any anomalies or interesting patterns
4. Provide actionable recommendations based on the data
5. Format your response in clear, concise markdown
```

**Integration Pattern**:
- Lambda functions serialize DataFrame results to JSON
- Bedrock agent receives structured data payload
- Agent generates human-readable insights
- Results are formatted for Slack presentation

### 5. Slack Integration Architecture

**Webhook Configuration**:
- **Channel**: `#slack-lambda-test`
- **Message Format**: Rich formatting with code blocks and attachments
- **Authentication**: Webhook URL stored in AWS Secrets Manager
- **Error Handling**: Retry logic with exponential backoff

**Message Structure**:
```json
{
  "channel": "#slack-lambda-test",
  "username": "Analytics Bot",
  "attachments": [
    {
      "color": "good",
      "title": "Analytics Results: {function_name}",
      "fields": [
        {"title": "Query Duration", "value": "{duration}ms", "short": true},
        {"title": "Rows Processed", "value": "{row_count}", "short": true}
      ],
      "text": "{bedrock_summary}"
    }
  ]
}
```

## Data Models

### Analytics Function Interface

**Standard Handler Signature (Python)**:
```python
def handler(event, context):
    """
    Standard Lambda handler for analytics functions
    
    Args:
        event: Lambda event containing query parameters
        context: Lambda runtime context
        
    Returns:
        dict: Standardized response with results and metadata
    """
    return {
        'statusCode': 200,
        'body': {
            'results': dataframe_dict,
            'metadata': {
                'rows': int,
                'columns': list,
                'execution_time_ms': float,
                'data_source': str
            }
        }
    }
```

**Standard Handler Signature (R)**:
```r
handler <- function(event, context) {
  # Analytics processing logic
  list(
    statusCode = 200,
    body = list(
      results = dataframe_list,
      metadata = list(
        rows = nrow(results),
        columns = colnames(results),
        execution_time_ms = as.numeric(proc_time),
        data_source = "s3://bucket/path"
      )
    )
  )
}
```

### Configuration Models

**Function Configuration Schema**:
```yaml
# analytics/config.yaml
functions:
  - name: "sales-analysis"
    runtime: "python"
    memory: 1024
    timeout: 300
    environment:
      DATA_BUCKET: "${data_bucket_name}"
      BEDROCK_AGENT_ID: "${bedrock_agent_id}"
  - name: "customer-segmentation"
    runtime: "r"
    memory: 2048
    timeout: 600
```

**Terraform Variable Schema**:
```hcl
variable "workshop_config" {
  description = "Workshop configuration"
  type = object({
    aws_profile = string
    region = string
    data_bucket_name = string
    slack_webhook_secret_name = string
    bedrock_model_id = string
  })
  default = {
    aws_profile = "ros-sandbox"
    region = "us-east-1"
    data_bucket_name = "workshop-data-lake"
    slack_webhook_secret_name = "slack-webhook-url"
    bedrock_model_id = "anthropic.claude-3-haiku-20240307-v1:0"
  }
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Lambda Factory Auto-Provisioning
*For any* analytics script file added to either the R or Python analytics folders, the Lambda Factory should automatically detect it and create a corresponding containerized lambda function with appropriate runtime configuration.
**Validates: Requirements 2.1, 2.2, 4.1, 4.2**

### Property 2: Runtime Library Integration
*For any* analytics function, it should use the correct data processing library for its runtime (Apache Arrow for R functions, Polars for Python functions).
**Validates: Requirements 2.3, 2.4**

### Property 3: Data Lake Query Capability
*For any* analytics function, it should be able to successfully query partitioned parquet files from the S3 data lake and return structured results.
**Validates: Requirements 2.5**

### Property 4: Partitioning Consistency
*For any* parquet files stored in the data lake, they should follow the same partitioning structure (year/region hierarchy).
**Validates: Requirements 3.3**

### Property 5: Query Performance Optimization
*For any* analytics query with partition filters, execution time should be significantly less than equivalent full-scan queries.
**Validates: Requirements 3.5**

### Property 6: Container Optimization
*For any* analytics function container, it should use AWS Lambda-optimized base images and include only necessary dependencies for its runtime.
**Validates: Requirements 4.3, 8.1, 8.3, 8.4**

### Property 7: IAM Security Configuration
*For any* lambda function created by the factory, it should have least-privilege IAM permissions that allow S3 data access but nothing more.
**Validates: Requirements 4.4, 9.4**

### Property 8: AI Summarization Integration
*For any* analytics function that returns a dataframe, the Bedrock agent should generate a summary and the system should integrate this into the execution flow.
**Validates: Requirements 5.2, 5.5**

### Property 9: Slack Integration Workflow
*For any* completed analytics function execution, the Slack integration should post results containing both raw data and AI-generated summaries to the designated channel.
**Validates: Requirements 6.1, 6.2**

### Property 10: Secure Credential Management
*For any* system component requiring credentials, it should read them from secure storage locations (secrets folder or AWS Secrets Manager) and never expose them in logs or code.
**Validates: Requirements 6.3, 9.1, 9.2, 9.3**

### Property 11: Message Formatting Standards
*For any* Slack message posted by the system, it should include properly formatted dataframe results with clear structure and readability.
**Validates: Requirements 6.5**

### Property 12: CI/CD Pipeline Triggering
*For any* approved pull request merge or direct push to main branch, the deployment pipeline should execute terraform deployments using the ros-sandbox AWS profile.
**Validates: Requirements 7.1, 7.2, 7.3, 7.4**

### Property 13: Container Performance Optimization
*For any* analytics function container, cold start time should be under 5 seconds and the container should be optimized for lambda execution.
**Validates: Requirements 8.2**

### Property 14: Security File Exclusion
*For any* sensitive files in the repository, they should be excluded from version control through proper .gitignore configuration.
**Validates: Requirements 9.5**

<function_calls>
<invoke name="prework">
<parameter name="featureName">data-lake-analytics-workshop

## Error Handling

### Lambda Function Error Handling

**Standardized Error Response Format**:
```json
{
  "statusCode": 500,
  "body": {
    "error": {
      "type": "DataProcessingError",
      "message": "Failed to read parquet file from S3",
      "details": {
        "bucket": "workshop-data-lake",
        "key": "raw/sample-dataset/year=2023/region=us-east/data.parquet",
        "aws_error": "NoSuchKey"
      }
    }
  }
}
```

**Error Categories and Handling**:

1. **Data Access Errors**:
   - S3 permission denied → Return 403 with clear message
   - File not found → Return 404 with suggested alternatives
   - Network timeouts → Implement exponential backoff retry

2. **Data Processing Errors**:
   - Schema mismatch → Return 422 with schema comparison
   - Memory exhaustion → Return 507 with memory usage details
   - Computation timeout → Return 408 with partial results if available

3. **Integration Errors**:
   - Bedrock API failures → Graceful degradation without AI summary
   - Slack webhook failures → Log error but don't fail main execution
   - Authentication errors → Return 401 with troubleshooting guidance

### Infrastructure Error Handling

**Terraform Error Recovery**:
- State file corruption → Automated backup and recovery procedures
- Resource creation failures → Rollback to previous known good state
- Dependency conflicts → Clear error messages with resolution steps

**GitHub Actions Error Handling**:
- Deployment failures → Automatic rollback to previous version
- Test failures → Block deployment with detailed failure reports
- Credential issues → Clear error messages without exposing secrets

### Monitoring and Alerting

**CloudWatch Integration**:
- Custom metrics for function execution times
- Error rate monitoring with automated alerts
- Cost monitoring for unexpected usage spikes

**Slack Error Notifications**:
- Critical infrastructure failures posted to admin channel
- Function error summaries posted to workshop channel
- Daily digest of system health metrics

## Testing Strategy

### Dual Testing Approach

The workshop employs both unit testing and property-based testing to ensure comprehensive coverage and correctness validation.

**Unit Tests**: Focus on specific examples, edge cases, and integration points
- Test specific data processing scenarios with known inputs/outputs
- Validate error handling with malformed data
- Test integration between components with mock services
- Verify configuration parsing and validation logic

**Property-Based Tests**: Verify universal properties across all inputs
- Test that all analytics functions follow the standard interface contract
- Verify that the Lambda Factory creates valid infrastructure for any script
- Ensure data lake partitioning consistency across all stored files
- Validate that AI summaries are generated for any valid dataframe input

### Testing Framework Configuration

**Python Testing Stack**:
- **Unit Tests**: pytest with fixtures for S3 and Lambda mocking
- **Property Tests**: Hypothesis library with custom generators
- **Integration Tests**: moto for AWS service mocking
- **Configuration**: Minimum 100 iterations per property test

**R Testing Stack**:
- **Unit Tests**: testthat framework with S3 mocking
- **Property Tests**: quickcheck-r library with custom generators
- **Integration Tests**: Custom AWS service mocks
- **Configuration**: Minimum 100 iterations per property test

**Terraform Testing**:
- **Unit Tests**: terraform validate and plan verification
- **Integration Tests**: terratest for infrastructure validation
- **Property Tests**: Verify factory pattern with generated script files

**Test Tagging Convention**:
Each property-based test must include a comment referencing its design document property:
```python
# Feature: data-lake-analytics-workshop, Property 1: Lambda Factory Auto-Provisioning
def test_lambda_factory_auto_provisioning(script_file):
    # Test implementation
```

### Test Data Management

**Synthetic Data Generation**:
- Automated generation of test parquet files with various schemas
- Geographic and temporal data patterns for realistic testing
- Configurable data sizes for performance testing

**Test Environment Isolation**:
- Separate AWS accounts/profiles for testing
- Isolated S3 buckets with test data
- Mock services for external dependencies during unit testing

### Continuous Testing Integration

**Pre-commit Hooks**:
- Run unit tests on changed files
- Validate Terraform syntax and formatting
- Check for credential leaks and security issues

**CI/CD Pipeline Testing**:
- Full test suite execution on pull requests
- Integration tests against staging environment
- Performance regression testing for lambda functions
- Infrastructure validation tests before deployment

**Educational Testing Guidelines**:
- Test examples serve as documentation for expected behavior
- Clear test names that explain the scenario being validated
- Comprehensive error message testing to help workshop participants debug issues
- Performance benchmarks to demonstrate optimization techniques