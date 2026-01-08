"""
AWS integration utilities for Lambda analytics functions.
"""

import boto3
import json
from typing import Dict, Any, Optional
from botocore.exceptions import ClientError


def get_secret(secret_name: str, region: str = None) -> str:
    """Retrieve secret from AWS Secrets Manager."""
    session = boto3.session.Session()
    client = session.client(
        service_name='secretsmanager',
        region_name=region
    )
    
    try:
        response = client.get_secret_value(SecretId=secret_name)
        return response['SecretString']
    except ClientError as e:
        raise Exception(f"Failed to retrieve secret {secret_name}: {str(e)}")


def list_s3_objects(bucket: str, prefix: str = "", max_keys: int = 1000) -> list:
    """List objects in S3 bucket with optional prefix filter."""
    s3_client = boto3.client('s3')
    
    try:
        response = s3_client.list_objects_v2(
            Bucket=bucket,
            Prefix=prefix,
            MaxKeys=max_keys
        )
        
        return response.get('Contents', [])
    except ClientError as e:
        raise Exception(f"Failed to list S3 objects: {str(e)}")


def get_s3_object_info(bucket: str, key: str) -> Dict[str, Any]:
    """Get metadata information about an S3 object."""
    s3_client = boto3.client('s3')
    
    try:
        response = s3_client.head_object(Bucket=bucket, Key=key)
        return {
            'size': response.get('ContentLength', 0),
            'last_modified': response.get('LastModified'),
            'content_type': response.get('ContentType'),
            'etag': response.get('ETag', '').strip('"'),
            'metadata': response.get('Metadata', {})
        }
    except ClientError as e:
        raise Exception(f"Failed to get S3 object info: {str(e)}")


def invoke_bedrock_agent(agent_id: str, 
                        session_id: str, 
                        input_text: str,
                        region: str = None) -> str:
    """Invoke Bedrock agent for AI processing."""
    client = boto3.client('bedrock-agent-runtime', region_name=region)
    
    try:
        response = client.invoke_agent(
            agentId=agent_id,
            agentAliasId='TSTALIASID',
            sessionId=session_id,
            inputText=input_text
        )
        
        # Extract response text from streaming response
        completion = ""
        for event in response.get('completion', []):
            if 'chunk' in event:
                chunk = event['chunk']
                if 'bytes' in chunk:
                    completion += chunk['bytes'].decode('utf-8')
        
        return completion
        
    except ClientError as e:
        raise Exception(f"Failed to invoke Bedrock agent: {str(e)}")


def send_cloudwatch_metric(metric_name: str, 
                          value: float, 
                          unit: str = 'Count',
                          namespace: str = 'Analytics/Workshop',
                          dimensions: Optional[Dict[str, str]] = None) -> None:
    """Send custom metric to CloudWatch."""
    cloudwatch = boto3.client('cloudwatch')
    
    metric_data = {
        'MetricName': metric_name,
        'Value': value,
        'Unit': unit
    }
    
    if dimensions:
        metric_data['Dimensions'] = [
            {'Name': k, 'Value': v} for k, v in dimensions.items()
        ]
    
    try:
        cloudwatch.put_metric_data(
            Namespace=namespace,
            MetricData=[metric_data]
        )
    except ClientError as e:
        print(f"Warning: Failed to send CloudWatch metric: {str(e)}")


def get_parameter_store_value(parameter_name: str, decrypt: bool = True) -> str:
    """Get value from AWS Systems Manager Parameter Store."""
    ssm_client = boto3.client('ssm')
    
    try:
        response = ssm_client.get_parameter(
            Name=parameter_name,
            WithDecryption=decrypt
        )
        return response['Parameter']['Value']
    except ClientError as e:
        raise Exception(f"Failed to get parameter {parameter_name}: {str(e)}")


def assume_role(role_arn: str, session_name: str) -> Dict[str, str]:
    """Assume an IAM role and return temporary credentials."""
    sts_client = boto3.client('sts')
    
    try:
        response = sts_client.assume_role(
            RoleArn=role_arn,
            RoleSessionName=session_name
        )
        
        credentials = response['Credentials']
        return {
            'AccessKeyId': credentials['AccessKeyId'],
            'SecretAccessKey': credentials['SecretAccessKey'],
            'SessionToken': credentials['SessionToken']
        }
    except ClientError as e:
        raise Exception(f"Failed to assume role {role_arn}: {str(e)}")