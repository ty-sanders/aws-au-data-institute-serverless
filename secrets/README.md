# Secrets and Credential Management

This directory manages sensitive credentials and configuration files for the Data Lake Analytics Workshop. All actual secret files are excluded from version control through `.gitignore` configuration.

## ⚠️ Security Notice

**NEVER commit actual secrets to version control!**

All files in this directory containing sensitive information are automatically excluded from git tracking. This includes:
- `*.json`, `*.yaml`, `*.yml` files
- `*.env`, `*.key`, `*.pem` files
- `slack-webhook-url`
- `aws-credentials`
- Any file with `.secret` or `.credentials` extension

## Directory Structure

```
secrets/
├── templates/           # Template files for reference (safe to commit)
├── slack-webhook-url   # Slack webhook URL (gitignored)
├── aws-credentials     # AWS credential overrides (gitignored)
└── README.md          # This file (safe to commit)
```

## Required Secrets

### 1. Slack Webhook URL

**File**: `slack-webhook-url`
**Purpose**: Webhook URL for posting analytics results to Slack
**Format**: Plain text URL

```bash
# Create the file with your webhook URL
echo "https://hooks.slack.com/services/YOUR/WEBHOOK/URL" > secrets/slack-webhook-url
```

**How to get a Slack webhook URL**:
1. Go to your Slack workspace settings
2. Navigate to "Apps" → "Manage" → "Custom Integrations"
3. Click "Incoming Webhooks" → "Add Configuration"
4. Select the `#slack-lambda-test` channel
5. Copy the webhook URL to the `slack-webhook-url` file

### 2. AWS Credentials (Optional)

**File**: `aws-credentials`
**Purpose**: Override default AWS CLI profile credentials
**Format**: AWS credentials file format

```ini
[ros-sandbox]
aws_access_key_id = YOUR_ACCESS_KEY
aws_secret_access_key = YOUR_SECRET_KEY
region = us-east-1
```

**Note**: This is only needed if you can't use the standard AWS CLI profile configuration.

## Template Files

### Slack Webhook Template

**File**: `templates/slack-webhook-url.template`

```
YOUR_SLACK_WEBHOOK_URL_HERE
```

Replace with your actual Slack webhook URL from the Slack API.

### AWS Credentials Template

**File**: `templates/aws-credentials.template`

```ini
[ros-sandbox]
aws_access_key_id = YOUR_ACCESS_KEY_HERE
aws_secret_access_key = YOUR_SECRET_ACCESS_KEY_HERE
region = us-east-1
output = json
```

## Security Best Practices

### File Permissions

Set restrictive permissions on secret files:

```bash
# Make secret files readable only by owner
chmod 600 secrets/slack-webhook-url
chmod 600 secrets/aws-credentials
```

### Environment Variables

For local development, you can also use environment variables:

```bash
# Export environment variables
export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/YOUR/WEBHOOK/URL"
export AWS_PROFILE="ros-sandbox"
```

### AWS Secrets Manager Integration

In production, secrets are managed through AWS Secrets Manager:

- **Slack Webhook**: Stored as `workshop/slack-webhook-url`
- **Database Credentials**: Stored as `workshop/database-credentials`
- **API Keys**: Stored as `workshop/api-keys`

The Terraform configuration automatically creates and manages these secrets.

## Local Development Setup

### 1. Copy Templates

```bash
# Copy template files and customize
cp secrets/templates/slack-webhook-url.template secrets/slack-webhook-url
cp secrets/templates/aws-credentials.template secrets/aws-credentials

# Edit files with your actual credentials
nano secrets/slack-webhook-url
nano secrets/aws-credentials
```

### 2. Verify Permissions

```bash
# Check that secret files are properly ignored
git status

# Should not show any files from secrets/ directory
# (except README.md and templates/)
```

### 3. Test Configuration

```bash
# Test AWS credentials
aws sts get-caller-identity --profile ros-sandbox

# Test Slack webhook (optional)
curl -X POST -H 'Content-type: application/json' \
  --data '{"text":"Test message from workshop setup"}' \
  $(cat secrets/slack-webhook-url)
```

## Production Deployment

### AWS Secrets Manager

Secrets are automatically created in AWS Secrets Manager during Terraform deployment:

```bash
# Deploy secrets to AWS
cd terraform
terraform apply -target=module.secrets

# Verify secrets are created
aws secretsmanager list-secrets --profile ros-sandbox
```

### Lambda Function Access

Lambda functions automatically receive access to secrets through:
- IAM roles with appropriate permissions
- Environment variables pointing to secret ARNs
- AWS SDK integration for secret retrieval

## Troubleshooting

### Common Issues

1. **Permission Denied**
   ```bash
   # Fix file permissions
   chmod 600 secrets/*
   ```

2. **Secrets Not Found**
   ```bash
   # Verify files exist and are not empty
   ls -la secrets/
   cat secrets/slack-webhook-url
   ```

3. **AWS Access Issues**
   ```bash
   # Test AWS CLI configuration
   aws configure list --profile ros-sandbox
   aws sts get-caller-identity --profile ros-sandbox
   ```

4. **Slack Webhook Errors**
   ```bash
   # Test webhook URL manually
   curl -X POST -H 'Content-type: application/json' \
     --data '{"text":"Test"}' \
     $(cat secrets/slack-webhook-url)
   ```

### Security Audit

Regularly audit secret access:

```bash
# Check git status to ensure no secrets are tracked
git status --ignored

# Verify .gitignore is working
git check-ignore secrets/slack-webhook-url

# Review file permissions
ls -la secrets/
```

## Emergency Procedures

### Credential Rotation

If credentials are compromised:

1. **Immediately revoke** the compromised credentials
2. **Generate new** credentials/webhook URLs
3. **Update** local secret files
4. **Redeploy** infrastructure with new secrets
5. **Verify** all systems are working with new credentials

### Secret Recovery

If secret files are accidentally deleted:

1. **Check** AWS Secrets Manager for backed-up values
2. **Regenerate** credentials if necessary
3. **Update** local files from templates
4. **Test** configuration before deployment

## Compliance Notes

- All secrets are encrypted at rest in AWS Secrets Manager
- Access to secrets is logged in CloudTrail
- IAM policies enforce least-privilege access
- Regular credential rotation is recommended
- No secrets are stored in application code or version control