#!/bin/bash

# Deployment Validation Script for Data Lake Analytics Workshop
# This script validates that the Terraform deployment was successful and all resources are properly configured.

set -euo pipefail

# Configuration
AWS_PROFILE="${AWS_PROFILE:-ros-sandbox}"
AWS_REGION="${AWS_REGION:-us-east-1}"
TERRAFORM_DIR="${TERRAFORM_DIR:-terraform}"
VERBOSE="${VERBOSE:-false}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_verbose() {
    if [[ "$VERBOSE" == "true" ]]; then
        echo -e "${BLUE}[DEBUG]${NC} $1"
    fi
}

# Validation counters
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0

# Function to run a validation check
run_check() {
    local check_name="$1"
    local check_command="$2"
    local expected_result="${3:-0}"
    
    TOTAL_CHECKS=$((TOTAL_CHECKS + 1))
    log_info "Checking: $check_name"
    
    if eval "$check_command" > /dev/null 2>&1; then
        if [[ $? -eq $expected_result ]]; then
            log_success "$check_name: PASS"
            PASSED_CHECKS=$((PASSED_CHECKS + 1))
            return 0
        else
            log_error "$check_name: FAIL (unexpected exit code)"
            FAILED_CHECKS=$((FAILED_CHECKS + 1))
            return 1
        fi
    else
        log_error "$check_name: FAIL"
        FAILED_CHECKS=$((FAILED_CHECKS + 1))
        return 1
    fi
}

# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Validate prerequisites
validate_prerequisites() {
    log_info "Validating prerequisites..."
    
    # Check required commands
    local required_commands=("aws" "terraform" "docker" "jq")
    for cmd in "${required_commands[@]}"; do
        if command_exists "$cmd"; then
            log_success "$cmd is installed"
        else
            log_error "$cmd is not installed or not in PATH"
            exit 1
        fi
    done
    
    # Check AWS CLI configuration
    if aws sts get-caller-identity --profile "$AWS_PROFILE" > /dev/null 2>&1; then
        local account_id=$(aws sts get-caller-identity --profile "$AWS_PROFILE" --query 'Account' --output text)
        log_success "AWS CLI configured for account: $account_id"
    else
        log_error "AWS CLI not configured or invalid credentials for profile: $AWS_PROFILE"
        exit 1
    fi
    
    # Check Docker daemon
    if docker info > /dev/null 2>&1; then
        log_success "Docker daemon is running"
    else
        log_error "Docker daemon is not running"
        exit 1
    fi
}

# Validate Terraform state
validate_terraform() {
    log_info "Validating Terraform deployment..."
    
    if [[ ! -d "$TERRAFORM_DIR" ]]; then
        log_error "Terraform directory not found: $TERRAFORM_DIR"
        exit 1
    fi
    
    cd "$TERRAFORM_DIR"
    
    # Check if Terraform is initialized
    if [[ -d ".terraform" ]]; then
        log_success "Terraform is initialized"
    else
        log_error "Terraform not initialized. Run 'terraform init' first."
        exit 1
    fi
    
    # Check Terraform state
    if terraform show > /dev/null 2>&1; then
        log_success "Terraform state is valid"
    else
        log_error "Terraform state is invalid or empty"
        exit 1
    fi
    
    # Get Terraform outputs
    log_info "Retrieving Terraform outputs..."
    if terraform output -json > terraform_outputs.json 2>/dev/null; then
        log_success "Terraform outputs retrieved"
    else
        log_error "Failed to retrieve Terraform outputs"
        exit 1
    fi
    
    cd - > /dev/null
}

# Validate AWS resources
validate_aws_resources() {
    log_info "Validating AWS resources..."
    
    local outputs_file="$TERRAFORM_DIR/terraform_outputs.json"
    
    if [[ ! -f "$outputs_file" ]]; then
        log_error "Terraform outputs file not found"
        exit 1
    fi
    
    # Extract resource information from Terraform outputs
    local bucket_name=$(jq -r '.data_lake_bucket_name.value // empty' "$outputs_file")
    local function_names=$(jq -r '.lambda_function_names.value // {} | to_entries[] | .value' "$outputs_file" 2>/dev/null || echo "")
    
    # Validate S3 bucket
    if [[ -n "$bucket_name" ]]; then
        run_check "S3 bucket exists" "aws s3api head-bucket --bucket '$bucket_name' --profile '$AWS_PROFILE'"
        
        # Check bucket contents
        local object_count=$(aws s3api list-objects-v2 --bucket "$bucket_name" --profile "$AWS_PROFILE" --query 'KeyCount' --output text 2>/dev/null || echo "0")
        if [[ "$object_count" -gt 0 ]]; then
            log_success "S3 bucket contains $object_count objects"
        else
            log_warning "S3 bucket is empty (sample data may not be uploaded)"
        fi
    else
        log_warning "S3 bucket name not found in Terraform outputs"
    fi
    
    # Validate Lambda functions
    if [[ -n "$function_names" ]]; then
        while IFS= read -r function_name; do
            if [[ -n "$function_name" && "$function_name" != "null" ]]; then
                run_check "Lambda function exists: $function_name" \
                    "aws lambda get-function --function-name '$function_name' --profile '$AWS_PROFILE'"
                
                # Check function configuration
                local runtime=$(aws lambda get-function --function-name "$function_name" --profile "$AWS_PROFILE" --query 'Configuration.PackageType' --output text 2>/dev/null || echo "")
                if [[ "$runtime" == "Image" ]]; then
                    log_success "Lambda function $function_name uses container image"
                else
                    log_warning "Lambda function $function_name not using container image: $runtime"
                fi
            fi
        done <<< "$function_names"
    else
        log_warning "No Lambda functions found in Terraform outputs"
    fi
    
    # Validate ECR repositories
    local ecr_repos=$(aws ecr describe-repositories --profile "$AWS_PROFILE" --query 'repositories[?contains(repositoryName, `workshop`)].repositoryName' --output text 2>/dev/null || echo "")
    if [[ -n "$ecr_repos" ]]; then
        local repo_count=$(echo "$ecr_repos" | wc -w)
        log_success "Found $repo_count ECR repositories"
        
        # Check for images in repositories
        for repo in $ecr_repos; do
            local image_count=$(aws ecr list-images --repository-name "$repo" --profile "$AWS_PROFILE" --query 'length(imageIds)' --output text 2>/dev/null || echo "0")
            if [[ "$image_count" -gt 0 ]]; then
                log_success "ECR repository $repo contains $image_count images"
            else
                log_warning "ECR repository $repo is empty"
            fi
        done
    else
        log_warning "No ECR repositories found"
    fi
    
    # Validate CloudWatch log groups
    local log_groups=$(aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/workshop" --profile "$AWS_PROFILE" --query 'logGroups[].logGroupName' --output text 2>/dev/null || echo "")
    if [[ -n "$log_groups" ]]; then
        local log_group_count=$(echo "$log_groups" | wc -w)
        log_success "Found $log_group_count CloudWatch log groups"
    else
        log_warning "No CloudWatch log groups found"
    fi
    
    # Validate Secrets Manager secrets
    local secrets=$(aws secretsmanager list-secrets --profile "$AWS_PROFILE" --query 'SecretList[?contains(Name, `workshop`) || contains(Name, `slack`)].Name' --output text 2>/dev/null || echo "")
    if [[ -n "$secrets" ]]; then
        local secret_count=$(echo "$secrets" | wc -w)
        log_success "Found $secret_count Secrets Manager secrets"
    else
        log_warning "No Secrets Manager secrets found"
    fi
}

# Test Lambda function execution
test_lambda_functions() {
    log_info "Testing Lambda function execution..."
    
    local outputs_file="$TERRAFORM_DIR/terraform_outputs.json"
    local function_names=$(jq -r '.lambda_function_names.value // {} | to_entries[] | .value' "$outputs_file" 2>/dev/null || echo "")
    
    if [[ -z "$function_names" ]]; then
        log_warning "No Lambda functions to test"
        return
    fi
    
    # Test first function (or up to 3 functions)
    local test_count=0
    while IFS= read -r function_name && [[ $test_count -lt 3 ]]; do
        if [[ -n "$function_name" && "$function_name" != "null" ]]; then
            log_info "Testing function: $function_name"
            
            # Create test payload
            local test_payload='{"test": true, "validation": true, "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"}'
            
            # Invoke function
            local response_file="/tmp/lambda_response_$$.json"
            if aws lambda invoke \
                --function-name "$function_name" \
                --payload "$test_payload" \
                --profile "$AWS_PROFILE" \
                "$response_file" > /dev/null 2>&1; then
                
                # Check response
                if jq -e '.errorMessage' "$response_file" > /dev/null 2>&1; then
                    local error_msg=$(jq -r '.errorMessage' "$response_file")
                    log_error "Function $function_name failed: $error_msg"
                else
                    log_success "Function $function_name executed successfully"
                fi
            else
                log_error "Failed to invoke function $function_name"
            fi
            
            # Clean up
            rm -f "$response_file"
            test_count=$((test_count + 1))
        fi
    done <<< "$function_names"
}

# Validate monitoring setup
validate_monitoring() {
    log_info "Validating monitoring setup..."
    
    # Check CloudWatch alarms
    local alarms=$(aws cloudwatch describe-alarms --alarm-name-prefix "workshop" --profile "$AWS_PROFILE" --query 'MetricAlarms[].AlarmName' --output text 2>/dev/null || echo "")
    if [[ -n "$alarms" ]]; then
        local alarm_count=$(echo "$alarms" | wc -w)
        log_success "Found $alarm_count CloudWatch alarms"
    else
        log_warning "No CloudWatch alarms found"
    fi
    
    # Check CloudWatch dashboards
    local dashboards=$(aws cloudwatch list-dashboards --dashboard-name-prefix "workshop" --profile "$AWS_PROFILE" --query 'DashboardEntries[].DashboardName' --output text 2>/dev/null || echo "")
    if [[ -n "$dashboards" ]]; then
        local dashboard_count=$(echo "$dashboards" | wc -w)
        log_success "Found $dashboard_count CloudWatch dashboards"
    else
        log_warning "No CloudWatch dashboards found"
    fi
}

# Generate validation report
generate_report() {
    local success_rate=0
    if [[ $TOTAL_CHECKS -gt 0 ]]; then
        success_rate=$((PASSED_CHECKS * 100 / TOTAL_CHECKS))
    fi
    
    echo ""
    echo "=========================================="
    echo "DEPLOYMENT VALIDATION REPORT"
    echo "=========================================="
    echo "Total Checks: $TOTAL_CHECKS"
    echo "Passed: $PASSED_CHECKS"
    echo "Failed: $FAILED_CHECKS"
    echo "Success Rate: $success_rate%"
    echo "Timestamp: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "AWS Profile: $AWS_PROFILE"
    echo "AWS Region: $AWS_REGION"
    echo "=========================================="
    
    if [[ $FAILED_CHECKS -eq 0 ]]; then
        log_success "All validation checks passed! The workshop is ready for use."
        echo ""
        echo "Next steps:"
        echo "1. Run the integration test: python scripts/integration_test.py"
        echo "2. Access the CloudWatch dashboard to monitor performance"
        echo "3. Test Lambda functions using the AWS Console or CLI"
        echo "4. Review the workshop documentation in docs/"
        return 0
    else
        log_error "Some validation checks failed. Please review the errors above."
        echo ""
        echo "Troubleshooting steps:"
        echo "1. Check AWS permissions and credentials"
        echo "2. Verify Terraform deployment completed successfully"
        echo "3. Review CloudWatch logs for Lambda function errors"
        echo "4. Ensure Docker images were built and pushed to ECR"
        echo "5. Check the troubleshooting guide: docs/TROUBLESHOOTING.md"
        return 1
    fi
}

# Main execution
main() {
    log_info "Starting deployment validation for Data Lake Analytics Workshop"
    log_info "AWS Profile: $AWS_PROFILE"
    log_info "AWS Region: $AWS_REGION"
    log_info "Terraform Directory: $TERRAFORM_DIR"
    echo ""
    
    validate_prerequisites
    validate_terraform
    validate_aws_resources
    test_lambda_functions
    validate_monitoring
    
    generate_report
}

# Handle script arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --profile)
            AWS_PROFILE="$2"
            shift 2
            ;;
        --region)
            AWS_REGION="$2"
            shift 2
            ;;
        --terraform-dir)
            TERRAFORM_DIR="$2"
            shift 2
            ;;
        --verbose)
            VERBOSE="true"
            shift
            ;;
        --help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --profile PROFILE      AWS profile to use (default: ros-sandbox)"
            echo "  --region REGION        AWS region (default: us-east-1)"
            echo "  --terraform-dir DIR    Terraform directory (default: terraform)"
            echo "  --verbose              Enable verbose output"
            echo "  --help                 Show this help message"
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Run main function
main