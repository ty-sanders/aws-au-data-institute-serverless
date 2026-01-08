# Data Lake Analytics Workshop - Troubleshooting Guide

## Common Issues and Solutions

### 1. AWS Configuration Issues

#### Problem: AWS CLI not configured or invalid credentials
```
Error: NoCredentialsError: Unable to locate credentials
```

**Solution:**
```bash
# Configure AWS CLI
aws configure --profile ros-sandbox
# Enter: Access Key ID, Secret Access Key, Region (us-east-1), Output format (json)

# Verify configuration
aws sts get-caller-identity --profile ros-sandbox

# Check if profile exists
aws configure list-profiles
```

#### Problem: Insufficient IAM permissions
```
Error: AccessDenied: User is not authorized to perform action
```

**Solution:**
1. Ensure your AWS user has the following managed policies:
   - `PowerUserAccess` (recommended for workshop)
   - Or specific policies for Lambda, S3, ECR, Bedrock, Secrets Manager

2. Check specific permissions:
```bash
# Test Lambda permissions
aws lambda list-functions --profile ros-sandbox

# Test S3 permissions
aws s3 ls --profile ros-sandbox

# Test ECR permissions
aws ecr describe-repositories --profile ros-sandbox
```

### 2. Terraform Issues

#### Problem: Terraform initialization fails
```
Error: Failed to install provider
```

**Solution:**
```bash
cd terraform

# Clear Terraform cache
rm -rf .terraform .terraform.lock.hcl

# Reinitialize
terraform init

# If behind corporate firewall, configure proxy
export HTTPS_PROXY=http://your-proxy:port
terraform init
```

#### Problem: Terraform state lock
```
Error: Error acquiring the state lock
```

**Solution:**
```bash
# Force unlock (use with caution)
terraform force-unlock <lock-id>

# Or wait for lock to expire (usually 15 minutes)
```

#### Problem: Resource already exists
```
Error: Resource already exists
```

**Solution:**
```bash
# Import existing resource
terraform import aws_s3_bucket.example bucket-name

# Or destroy and recreate
terraform destroy -target=aws_s3_bucket.example
terraform apply
```

### 3. Docker and Container Issues

#### Problem: Docker daemon not running
```
Error: Cannot connect to the Docker daemon
```

**Solution:**
```bash
# Start Docker daemon (Linux/macOS)
sudo systemctl start docker

# Or start Docker Desktop (Windows/macOS)
# Check Docker status
docker info
```

#### Problem: ECR login fails
```
Error: no basic auth credentials
```

**Solution:**
```bash
# Get ECR login token
aws ecr get-login-password --region us-east-1 --profile ros-sandbox

# Login to ECR
aws ecr get-login-password --region us-east-1 --profile ros-sandbox | \
  docker login --username AWS --password-stdin <account-id>.dkr.ecr.us-east-1.amazonaws.com

# Verify login
docker system info | grep -i registry
```

#### Problem: Container build fails
```
Error: failed to solve with frontend dockerfile.v0
```

**Solution:**
```bash
# Check Dockerfile syntax
cd terraform/modules/lambda-factory/dockerfiles
docker build -f Dockerfile.python -t test-build .

# Check available disk space
df -h

# Clean up Docker resources
docker system prune -a
```

### 4. Lambda Function Issues

#### Problem: Function timeout
```
Error: Task timed out after 300.00 seconds
```

**Solution:**
1. Increase timeout in Terraform:
```hcl
# In terraform/variables.tf
lambda_timeout = 600  # 10 minutes
```

2. Optimize function code:
   - Reduce data processing volume
   - Use more efficient algorithms
   - Increase memory allocation

#### Problem: Out of memory error
```
Error: Runtime exited with error: signal: killed
```

**Solution:**
1. Increase memory allocation:
```hcl
# In terraform/variables.tf
lambda_memory_size = 2048  # 2GB
```

2. Monitor memory usage:
```bash
# Check CloudWatch metrics
aws logs filter-log-events \
  --log-group-name "/aws/lambda/workshop-python-sales-analysis" \
  --filter-pattern "REPORT" \
  --profile ros-sandbox
```

#### Problem: Import errors in Lambda
```
Error: No module named 'polars'
```

**Solution:**
1. Verify requirements.txt includes all dependencies
2. Rebuild container:
```bash
cd terraform
terraform apply -replace="null_resource.docker_build_and_push[\"sales_analysis\"]"
```

### 5. Data Lake Issues

#### Problem: S3 access denied
```
Error: AccessDenied: Access Denied
```

**Solution:**
1. Check S3 bucket policy:
```bash
aws s3api get-bucket-policy --bucket <bucket-name> --profile ros-sandbox
```

2. Verify IAM role permissions:
```bash
aws iam get-role-policy \
  --role-name workshop-python-sales-analysis-execution-role \
  --policy-name workshop-python-sales-analysis-execution-role-s3-access \
  --profile ros-sandbox
```

#### Problem: Data not found in S3
```
Error: FileNotFoundError: No such file or directory
```

**Solution:**
1. Generate sample data:
```bash
python scripts/generate_sample_data.py --output-dir data/sample-dataset
```

2. Upload to S3:
```bash
aws s3 sync data/sample-dataset s3://<bucket-name>/raw/ --profile ros-sandbox
```

3. Verify data exists:
```bash
aws s3 ls s3://<bucket-name>/raw/ --recursive --profile ros-sandbox
```

### 6. Bedrock Integration Issues

#### Problem: Bedrock model not available
```
Error: ValidationException: The requested model is not available
```

**Solution:**
1. Enable Claude 3 Haiku model in Bedrock console
2. Check model availability in your region:
```bash
aws bedrock list-foundation-models --region us-east-1 --profile ros-sandbox
```

3. Request model access if needed (AWS Console → Bedrock → Model access)

#### Problem: Bedrock agent not found
```
Error: ResourceNotFoundException: Agent not found
```

**Solution:**
1. Check if Bedrock agent was created:
```bash
aws bedrock-agent list-agents --profile ros-sandbox
```

2. Verify agent ID in Terraform output:
```bash
cd terraform
terraform output bedrock_agent_id
```

### 7. Slack Integration Issues

#### Problem: Slack webhook not working
```
Error: 404 Not Found
```

**Solution:**
1. Verify webhook URL in Secrets Manager:
```bash
aws secretsmanager get-secret-value \
  --secret-id "workshop/slack-webhook-url" \
  --profile ros-sandbox
```

2. Test webhook manually:
```bash
curl -X POST -H 'Content-type: application/json' \
  --data '{"text":"Test message"}' \
  <webhook-url>
```

3. Update webhook URL if needed:
```bash
aws secretsmanager update-secret \
  --secret-id "workshop/slack-webhook-url" \
  --secret-string "https://hooks.slack.com/services/YOUR/NEW/URL" \
  --profile ros-sandbox
```

### 8. Performance Issues

#### Problem: Slow cold starts
```
Duration: 15000.00 ms (cold start)
```

**Solution:**
1. Enable provisioned concurrency:
```hcl
# In terraform/modules/lambda-factory/variables.tf
enable_provisioned_concurrency = true
provisioned_concurrency_count = 2
```

2. Optimize container images:
   - Use multi-stage builds (already implemented)
   - Pre-compile dependencies
   - Reduce image size

#### Problem: High memory usage
```
Max Memory Used: 950 MB
```

**Solution:**
1. Monitor memory patterns:
```bash
# View memory utilization metrics
aws cloudwatch get-metric-statistics \
  --namespace "Lambda/Performance" \
  --metric-name "MemoryUtilization" \
  --dimensions Name=FunctionName,Value=workshop-python-sales-analysis \
  --start-time 2024-01-01T00:00:00Z \
  --end-time 2024-01-02T00:00:00Z \
  --period 300 \
  --statistics Average \
  --profile ros-sandbox
```

2. Optimize data processing:
   - Process data in chunks
   - Use streaming operations
   - Clear variables after use

### 9. Monitoring and Debugging

#### Problem: No logs appearing in CloudWatch
```
No log streams found
```

**Solution:**
1. Check log group exists:
```bash
aws logs describe-log-groups \
  --log-group-name-prefix "/aws/lambda/workshop" \
  --profile ros-sandbox
```

2. Verify function execution:
```bash
aws lambda invoke \
  --function-name workshop-python-sales-analysis \
  --payload '{"test": true}' \
  --profile ros-sandbox \
  response.json
```

3. Check IAM permissions for CloudWatch Logs

#### Problem: Metrics not showing in dashboard
```
No data available
```

**Solution:**
1. Wait for metrics to populate (up to 15 minutes)
2. Verify dashboard configuration:
```bash
aws cloudwatch get-dashboard \
  --dashboard-name "workshop-performance-dashboard" \
  --profile ros-sandbox
```

3. Generate test load to create metrics:
```bash
# Invoke function multiple times
for i in {1..10}; do
  aws lambda invoke \
    --function-name workshop-python-sales-analysis \
    --payload '{"test": true}' \
    --profile ros-sandbox \
    response-$i.json
done
```

### 10. Cleanup Issues

#### Problem: Terraform destroy fails
```
Error: DependencyViolation: The resource cannot be deleted
```

**Solution:**
1. Destroy in specific order:
```bash
# Destroy Lambda functions first
terraform destroy -target="module.lambda_factory"

# Then destroy other resources
terraform destroy
```

2. Manual cleanup if needed:
```bash
# Delete ECR repositories
aws ecr delete-repository --repository-name workshop-python-sales-analysis --force --profile ros-sandbox

# Empty and delete S3 bucket
aws s3 rm s3://<bucket-name> --recursive --profile ros-sandbox
aws s3 rb s3://<bucket-name> --profile ros-sandbox
```

## Diagnostic Commands

### System Health Check
```bash
#!/bin/bash
echo "=== Workshop Health Check ==="

echo "1. AWS CLI Configuration:"
aws sts get-caller-identity --profile ros-sandbox

echo "2. Docker Status:"
docker info | grep -E "(Server Version|Storage Driver)"

echo "3. Terraform Status:"
cd terraform && terraform version

echo "4. Lambda Functions:"
aws lambda list-functions --query 'Functions[?starts_with(FunctionName, `workshop`)].FunctionName' --profile ros-sandbox

echo "5. S3 Buckets:"
aws s3 ls --profile ros-sandbox | grep workshop

echo "6. ECR Repositories:"
aws ecr describe-repositories --query 'repositories[?starts_with(repositoryName, `workshop`)].repositoryName' --profile ros-sandbox

echo "=== Health Check Complete ==="
```

### Performance Analysis
```bash
#!/bin/bash
echo "=== Performance Analysis ==="

FUNCTION_NAME="workshop-python-sales-analysis"

echo "1. Recent Invocations:"
aws logs filter-log-events \
  --log-group-name "/aws/lambda/$FUNCTION_NAME" \
  --filter-pattern "REPORT" \
  --start-time $(date -d '1 hour ago' +%s)000 \
  --query 'events[*].[eventId,message]' \
  --profile ros-sandbox

echo "2. Error Rate:"
aws logs filter-log-events \
  --log-group-name "/aws/lambda/$FUNCTION_NAME" \
  --filter-pattern "ERROR" \
  --start-time $(date -d '1 hour ago' +%s)000 \
  --profile ros-sandbox

echo "=== Analysis Complete ==="
```

## Getting Help

1. **AWS Documentation**: https://docs.aws.amazon.com/
2. **Terraform Documentation**: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
3. **Docker Documentation**: https://docs.docker.com/
4. **Workshop Repository Issues**: Create an issue with:
   - Error message (full text)
   - Steps to reproduce
   - Environment details (OS, versions)
   - Relevant log outputs

## Emergency Procedures

### Complete Reset
If everything is broken and you need to start fresh:

```bash
# 1. Destroy all Terraform resources
cd terraform
terraform destroy -auto-approve

# 2. Clean up any remaining resources manually
# (Check AWS Console for orphaned resources)

# 3. Reset local environment
rm -rf .terraform .terraform.lock.hcl terraform.tfstate*
docker system prune -a

# 4. Start over from Quick Start guide
```

### Partial Reset
If only specific components are broken:

```bash
# Reset specific Terraform resources
terraform destroy -target="module.lambda_factory"
terraform apply

# Rebuild specific Docker images
terraform apply -replace="null_resource.docker_build_and_push[\"sales_analysis\"]"

# Reset CloudWatch logs
aws logs delete-log-group --log-group-name "/aws/lambda/workshop-python-sales-analysis" --profile ros-sandbox
```