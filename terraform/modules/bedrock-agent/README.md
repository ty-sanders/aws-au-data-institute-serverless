# Bedrock Agent Terraform Module

This module creates an Amazon Bedrock agent optimized for analyzing and summarizing analytics function results. The agent uses Claude 3 Haiku for cost-effective AI-powered insights generation.

## Features

- **AI-Powered Analysis**: Uses Claude 3 Haiku for intelligent data summarization
- **Business-Focused**: Trained to provide actionable business insights
- **Cost-Optimized**: Configured for efficient token usage and cost management
- **Integration Ready**: Pre-configured for Lambda function integration
- **Monitoring**: CloudWatch logging and metrics support
- **Testing**: Includes test Lambda function for validation

## Architecture

### Agent Configuration

The Bedrock agent is configured with:
- **Foundation Model**: Claude 3 Haiku (cost-effective for summarization)
- **Specialized Instructions**: Optimized for analytics result interpretation
- **Business Context**: Understanding of e-commerce and sales metrics
- **Structured Output**: Consistent format for insights and recommendations

### Integration Pattern

```mermaid
graph LR
    A[Analytics Function] --> B[DataFrame Results]
    B --> C[Bedrock Agent]
    C --> D[AI Summary]
    D --> E[Slack Notification]
    D --> F[API Response]
```

## Usage

### Basic Usage

```hcl
module "bedrock_agent" {
  source = "./modules/bedrock-agent"
  
  agent_name        = "analytics-summarizer"
  agent_description = "AI agent for data lake analytics summarization"
  
  tags = {
    Environment = "workshop"
    Project     = "data-analytics"
  }
}
```

### Advanced Configuration

```hcl
module "bedrock_agent" {
  source = "./modules/bedrock-agent"
  
  agent_name              = "production-analytics-ai"
  agent_description       = "Production AI agent for analytics insights"
  foundation_model_id     = "anthropic.claude-3-sonnet-20240229-v1:0"  # More capable model
  
  # Custom configuration
  idle_session_ttl        = 1800  # 30 minutes
  enable_logging          = true
  log_retention_days      = 30
  
  # Advanced features
  enable_prompt_override  = true
  create_artifacts_bucket = true
  create_test_function    = true
  
  # Inference tuning
  inference_config = {
    temperature     = 0.3  # More deterministic
    top_p          = 0.8
    max_tokens     = 1024
    stop_sequences = ["END_ANALYSIS"]
  }
  
  tags = {
    Environment = "production"
    Project     = "data-analytics"
    CostCenter  = "engineering"
  }
}
```

### Integration with Lambda Factory

```hcl
# Create Bedrock agent
module "bedrock_agent" {
  source = "./modules/bedrock-agent"
  
  agent_name = "workshop-analytics-ai"
  tags       = local.common_tags
}

# Use agent in Lambda Factory
module "lambda_factory" {
  source = "./modules/lambda-factory"
  
  # Pass agent configuration
  enable_bedrock_integration = true
  bedrock_agent_id          = module.bedrock_agent.agent_id
  
  # Environment variables automatically include agent details
  additional_environment_variables = module.bedrock_agent.lambda_environment_variables
  
  depends_on = [module.bedrock_agent]
}
```

## Agent Instructions

The agent is configured with specialized instructions for analytics summarization:

### Core Capabilities
- DataFrame structure analysis
- Statistical summary interpretation
- Business trend identification
- Actionable insight generation
- Performance metric explanation

### Response Format
The agent provides structured responses with:
1. **Executive Summary**: Key findings overview
2. **Key Insights**: Most important metrics and trends
3. **Business Impact**: What the data means for business
4. **Recommendations**: Actionable next steps

### Example Agent Response

```
Executive Summary: Electronics category shows strong performance in US East region with $125K revenue, while Clothing demonstrates higher customer engagement with 450 unique customers.

Key Insights:
• Electronics generates highest revenue per transaction ($277.78 avg)
• US East outperforms US West by 27% in Electronics revenue
• Clothing category has better customer penetration (75% vs 71%)

Business Impact:
• Electronics is the premium revenue driver requiring inventory focus
• Regional preferences suggest targeted marketing opportunities
• Customer engagement varies significantly by category

Recommendations:
• Increase Electronics inventory in US East region
• Investigate US West Electronics performance gap
• Leverage Clothing's high engagement for cross-selling
• Analyze customer lifetime value by category
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| agent_name | Name of the Bedrock agent | `string` | `"analytics-summarizer"` | no |
| agent_description | Description of the agent | `string` | `"AI agent for analyzing analytics results"` | no |
| foundation_model_id | Foundation model ID | `string` | `"anthropic.claude-3-haiku-20240307-v1:0"` | no |
| custom_instruction | Custom instruction (overrides default) | `string` | `""` | no |
| idle_session_ttl | Session TTL in seconds | `number` | `3600` | no |
| enable_logging | Enable CloudWatch logging | `bool` | `true` | no |
| create_test_function | Create test Lambda function | `bool` | `true` | no |

## Outputs

| Name | Description |
|------|-------------|
| agent_id | Bedrock agent ID |
| agent_arn | Bedrock agent ARN |
| agent_alias_id | Agent alias ID for invocation |
| bedrock_agent_config | Complete configuration object |
| lambda_environment_variables | Environment variables for Lambda integration |
| test_commands | Commands for testing the agent |

## Testing

### Using the Test Function

The module creates a test Lambda function that demonstrates agent usage:

```bash
# Invoke test function
aws lambda invoke \
  --function-name analytics-summarizer-test-function \
  --payload '{"test_message": "Analyze sample data"}' \
  response.json

# View response
cat response.json
```

### Direct Agent Testing

```bash
# Test agent directly via AWS CLI
aws bedrock-agent-runtime invoke-agent \
  --agent-id AGENT_ID \
  --agent-alias-id ALIAS_ID \
  --session-id test-session-123 \
  --input-text "Analyze this sales data: {revenue: 50000, transactions: 200}" \
  --region us-east-1
```

### Python Integration Example

```python
import boto3
import json

def invoke_analytics_agent(agent_id, alias_id, analytics_data):
    client = boto3.client('bedrock-agent-runtime')
    
    input_text = f"""
    Analyze these analytics results:
    {json.dumps(analytics_data, indent=2)}
    
    Provide business insights and recommendations.
    """
    
    response = client.invoke_agent(
        agentId=agent_id,
        agentAliasId=alias_id,
        sessionId=f'session-{uuid.uuid4()}',
        inputText=input_text
    )
    
    # Extract response text
    completion = ""
    for event in response.get('completion', []):
        if 'chunk' in event:
            chunk = event['chunk']
            if 'bytes' in chunk:
                completion += chunk['bytes'].decode('utf-8')
    
    return completion
```

## Cost Optimization

### Model Selection
- **Claude 3 Haiku**: $0.25 per 1K tokens (recommended for cost efficiency)
- **Claude 3 Sonnet**: $3.00 per 1K tokens (better for complex analysis)
- **Claude 3 Opus**: $15.00 per 1K tokens (highest capability)

### Cost Management Strategies
1. **Optimize Prompts**: Reduce token usage with concise inputs
2. **Session Management**: Reuse sessions for related queries
3. **Batch Processing**: Combine multiple analytics results
4. **Response Limits**: Set appropriate max_tokens limits
5. **Monitoring**: Track usage with CloudWatch metrics

### Estimated Costs
- **Low Usage** (1K invocations/month): $5-20
- **Medium Usage** (10K invocations/month): $50-200  
- **High Usage** (100K invocations/month): $500-2000

## Security

### IAM Permissions
The agent requires minimal permissions:
- `bedrock:InvokeModel` for the specified foundation model
- CloudWatch logging permissions (if enabled)
- S3 access for artifacts bucket (if created)

### Data Privacy
- No data is stored permanently by the agent
- Session data expires based on TTL configuration
- All communications are encrypted in transit
- Agent instructions don't contain sensitive information

### Access Control
- Agent access controlled via IAM policies
- Session-based isolation
- Audit trail via CloudWatch logs
- Integration with AWS security services

## Monitoring

### CloudWatch Metrics
- `InvocationCount`: Number of agent invocations
- `InvocationLatency`: Response time metrics
- `InvocationErrors`: Error rate tracking
- `TokensUsed`: Token consumption monitoring

### Recommended Alarms
```hcl
resource "aws_cloudwatch_metric_alarm" "agent_error_rate" {
  alarm_name          = "bedrock-agent-high-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "InvocationErrors"
  namespace           = "AWS/Bedrock/Agent"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "High error rate for Bedrock agent"
  
  dimensions = {
    AgentId = module.bedrock_agent.agent_id
  }
}
```

### Log Analysis
```bash
# View agent logs
aws logs tail /aws/bedrock/agent/analytics-summarizer --follow

# Search for errors
aws logs filter-log-events \
  --log-group-name /aws/bedrock/agent/analytics-summarizer \
  --filter-pattern "ERROR"
```

## Troubleshooting

### Common Issues

1. **Agent Not Found**
   ```bash
   # Verify agent exists
   aws bedrock-agent get-agent --agent-id AGENT_ID
   
   # Check agent status
   aws bedrock-agent list-agents
   ```

2. **Permission Denied**
   ```bash
   # Check IAM permissions
   aws iam get-role-policy --role-name agent-execution-role --policy-name bedrock-access
   
   # Verify model access
   aws bedrock list-foundation-models --region us-east-1
   ```

3. **High Latency**
   - Check model selection (Haiku is fastest)
   - Optimize prompt length
   - Monitor token usage
   - Consider session reuse

4. **High Costs**
   - Review token consumption metrics
   - Optimize prompt templates
   - Implement response caching
   - Consider model downgrade

### Debug Commands

```bash
# Test agent connectivity
aws bedrock-agent-runtime invoke-agent \
  --agent-id AGENT_ID \
  --agent-alias-id ALIAS_ID \
  --session-id debug-session \
  --input-text "Hello, are you working?" \
  --region us-east-1

# Check agent configuration
aws bedrock-agent get-agent --agent-id AGENT_ID

# View recent invocations
aws logs describe-log-streams \
  --log-group-name /aws/bedrock/agent/analytics-summarizer \
  --order-by LastEventTime \
  --descending
```

## Examples

See the `examples/` directory for complete usage examples:
- `examples/basic/` - Basic agent setup
- `examples/with-knowledge-base/` - Agent with knowledge base integration
- `examples/custom-prompts/` - Advanced prompt customization
- `examples/production/` - Production-ready configuration