"""
Test function for Bedrock Agent
This Lambda function tests the Bedrock agent by sending sample analytics data.
"""

import json
import boto3
import uuid
from datetime import datetime

def handler(event, context):
    """
    Test the Bedrock agent with sample analytics data.
    """
    
    # Initialize Bedrock agent runtime client
    bedrock_client = boto3.client('bedrock-agent-runtime')
    
    # Extract test parameters from event
    test_message = event.get('test_message', 'Analyze this sample analytics data')
    session_id = event.get('session_id', f'test-session-{uuid.uuid4()}')
    
    # Sample analytics data to send to the agent
    sample_data = {
        "analysis_type": "sales_analysis",
        "results": [
            {
                "region": "us-east",
                "category": "Electronics",
                "total_revenue": 125000.50,
                "transaction_count": 450,
                "avg_transaction_amount": 277.78,
                "unique_customers": 320,
                "unique_products": 85
            },
            {
                "region": "us-west",
                "category": "Electronics", 
                "total_revenue": 98000.25,
                "transaction_count": 380,
                "avg_transaction_amount": 257.89,
                "unique_customers": 290,
                "unique_products": 78
            },
            {
                "region": "us-east",
                "category": "Clothing",
                "total_revenue": 75000.00,
                "transaction_count": 600,
                "avg_transaction_amount": 125.00,
                "unique_customers": 450,
                "unique_products": 120
            }
        ],
        "metadata": {
            "total_revenue": 298000.75,
            "total_transactions": 1430,
            "execution_time_ms": 2500,
            "analysis_timestamp": datetime.now().isoformat(),
            "data_source": "s3://workshop-data-lake/raw/sample-dataset/"
        },
        "summary_stats": {
            "regions_analyzed": 2,
            "categories_analyzed": 2,
            "avg_revenue_per_region": 149000.38,
            "top_performing_region": "us-east",
            "top_performing_category": "Electronics"
        }
    }
    
    # Create input text with sample data
    input_text = f"""
    {test_message}
    
    Here are the analytics results from our e-commerce data lake:
    
    {json.dumps(sample_data, indent=2)}
    
    Please analyze this data and provide insights about sales performance, regional trends, and recommendations for business optimization.
    """
    
    try:
        # Invoke the Bedrock agent
        response = bedrock_client.invoke_agent(
            agentId='${agent_id}',
            agentAliasId='${agent_alias_id}',
            sessionId=session_id,
            inputText=input_text
        )
        
        # Extract the response
        completion = ""
        for event in response.get('completion', []):
            if 'chunk' in event:
                chunk = event['chunk']
                if 'bytes' in chunk:
                    completion += chunk['bytes'].decode('utf-8')
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Agent test completed successfully',
                'session_id': session_id,
                'agent_response': completion,
                'input_data_summary': {
                    'total_revenue': sample_data['metadata']['total_revenue'],
                    'total_transactions': sample_data['metadata']['total_transactions'],
                    'regions': len(set(item['region'] for item in sample_data['results'])),
                    'categories': len(set(item['category'] for item in sample_data['results']))
                }
            }, default=str)
        }
        
    except Exception as e:
        print(f"Error invoking Bedrock agent: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': 'Failed to invoke Bedrock agent',
                'message': str(e),
                'session_id': session_id
            })
        }