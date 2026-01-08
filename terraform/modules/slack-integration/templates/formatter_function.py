"""
Slack Formatter Lambda Function

This function formats and sends analytics results to Slack channels.
It can be invoked directly or used as a utility function by other Lambda functions.
"""

import json
import os
import boto3
import requests
from datetime import datetime
from typing import Dict, Any, Optional


def handler(event, context):
    """
    Lambda handler for formatting and sending Slack messages.
    
    Args:
        event: Lambda event containing message data
        context: Lambda context
        
    Returns:
        dict: Response with status and message details
    """
    
    try:
        # Handle health check requests
        if event.get('health_check'):
            return handle_health_check()
        
        # Extract message parameters
        message_type = event.get('message_type', 'analytics_result')
        channel = event.get('channel', '${default_channel}')
        
        if message_type == 'analytics_result':
            return handle_analytics_result(event, channel)
        elif message_type == 'error':
            return handle_error_notification(event, channel)
        elif message_type == 'simple':
            return handle_simple_message(event, channel)
        else:
            return {
                'statusCode': 400,
                'body': json.dumps({
                    'error': f'Unknown message type: {message_type}'
                })
            }
    
    except Exception as e:
        print(f"Error in Slack formatter: {str(e)}")
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': 'Internal server error',
                'message': str(e)
            })
        }


def handle_analytics_result(event: Dict[str, Any], channel: str) -> Dict[str, Any]:
    """Handle analytics result formatting and sending."""
    
    # Extract analytics data
    title = event.get('title', 'Analytics Results')
    results = event.get('results', {})
    ai_summary = event.get('ai_summary')
    color = event.get('color', 'good')
    
    # Create Slack message
    message = create_analytics_message(title, results, ai_summary, color)
    
    # Send to Slack
    success = send_slack_message(message, channel)
    
    return {
        'statusCode': 200 if success else 500,
        'body': json.dumps({
            'message': 'Analytics result sent to Slack' if success else 'Failed to send to Slack',
            'channel': channel,
            'title': title
        })
    }


def handle_error_notification(event: Dict[str, Any], channel: str) -> Dict[str, Any]:
    """Handle error notification formatting and sending."""
    
    error_message = event.get('error_message', 'Unknown error occurred')
    function_name = event.get('function_name')
    
    # Create error message
    message = create_error_message(error_message, function_name)
    
    # Send to Slack
    success = send_slack_message(message, channel)
    
    return {
        'statusCode': 200 if success else 500,
        'body': json.dumps({
            'message': 'Error notification sent to Slack' if success else 'Failed to send error to Slack',
            'channel': channel,
            'error': error_message
        })
    }


def handle_simple_message(event: Dict[str, Any], channel: str) -> Dict[str, Any]:
    """Handle simple text message."""
    
    text = event.get('text', 'Test message')
    username = event.get('username', '${default_username}')
    
    message = {
        'text': text,
        'username': username,
        'icon_emoji': ':robot_face:'
    }
    
    # Send to Slack
    success = send_slack_message(message, channel)
    
    return {
        'statusCode': 200 if success else 500,
        'body': json.dumps({
            'message': 'Simple message sent to Slack' if success else 'Failed to send message to Slack',
            'channel': channel,
            'text': text
        })
    }


def handle_health_check() -> Dict[str, Any]:
    """Handle health check requests."""
    
    # Test Slack connectivity
    test_message = {
        'text': f'Health check - {datetime.now().isoformat()}',
        'username': '${default_username}',
        'icon_emoji': ':white_check_mark:'
    }
    
    success = send_slack_message(test_message, '${default_channel}')
    
    return {
        'statusCode': 200 if success else 500,
        'body': json.dumps({
            'health_status': 'healthy' if success else 'unhealthy',
            'timestamp': datetime.now().isoformat(),
            'slack_connectivity': success
        })
    }


def create_analytics_message(title: str, 
                           results: Dict[str, Any], 
                           ai_summary: Optional[str] = None,
                           color: str = 'good') -> Dict[str, Any]:
    """Create formatted analytics message for Slack."""
    
    # Extract metadata
    metadata = results.get('metadata', {})
    
    # Create fields for key metrics
    fields = []
    
    if 'execution_time_ms' in metadata:
        fields.append({
            'title': 'Execution Time',
            'value': f"{metadata['execution_time_ms']:.2f}ms",
            'short': True
        })
    
    if 'rows' in metadata:
        fields.append({
            'title': 'Rows Processed',
            'value': format_number(metadata['rows']),
            'short': True
        })
    
    # Add custom fields from results
    if 'total_revenue' in results:
        fields.append({
            'title': 'Total Revenue',
            'value': format_currency(results['total_revenue']),
            'short': True
        })
    
    if 'total_transactions' in results:
        fields.append({
            'title': 'Transactions',
            'value': format_number(results['total_transactions']),
            'short': True
        })
    
    # Create attachment
    attachment = {
        'color': color,
        'title': title,
        'fields': fields,
        'footer': 'Data Lake Analytics Workshop',
        'ts': int(datetime.now().timestamp())
    }
    
    if ai_summary:
        attachment['text'] = ai_summary
    else:
        attachment['text'] = 'Analytics processing completed successfully'
    
    return {
        'username': '${default_username}',
        'icon_emoji': ':chart_with_upwards_trend:',
        'attachments': [attachment]
    }


def create_error_message(error_message: str, function_name: Optional[str] = None) -> Dict[str, Any]:
    """Create formatted error message for Slack."""
    
    title = f'Analytics Function Error'
    if function_name:
        title += f' - {function_name}'
    
    attachment = {
        'color': 'danger',
        'title': title,
        'text': error_message,
        'footer': 'Data Lake Analytics Workshop',
        'ts': int(datetime.now().timestamp())
    }
    
    return {
        'username': '${default_username}',
        'icon_emoji': ':warning:',
        'attachments': [attachment]
    }


def send_slack_message(message: Dict[str, Any], channel: str) -> bool:
    """Send message to Slack via webhook."""
    
    try:
        # Get webhook URL from Secrets Manager
        webhook_url = get_webhook_url()
        
        # Add channel to message
        message['channel'] = channel
        
        # Send to Slack
        response = requests.post(
            webhook_url,
            json=message,
            timeout=30,
            headers={'Content-Type': 'application/json'}
        )
        
        response.raise_for_status()
        print(f"Message sent successfully to {channel}")
        return True
        
    except Exception as e:
        print(f"Failed to send Slack message: {str(e)}")
        return False


def get_webhook_url() -> str:
    """Get Slack webhook URL from AWS Secrets Manager."""
    
    secrets_client = boto3.client('secretsmanager')
    
    try:
        response = secrets_client.get_secret_value(
            SecretId='${webhook_secret_name}'
        )
        return response['SecretString']
    except Exception as e:
        raise Exception(f"Failed to retrieve Slack webhook URL: {str(e)}")


def format_number(value: float) -> str:
    """Format large numbers with appropriate suffixes."""
    if abs(value) >= 1_000_000_000:
        return f"{value / 1_000_000_000:.1f}B"
    elif abs(value) >= 1_000_000:
        return f"{value / 1_000_000:.1f}M"
    elif abs(value) >= 1_000:
        return f"{value / 1_000:.1f}K"
    else:
        return f"{value:,.0f}"


def format_currency(value: float, currency: str = 'USD') -> str:
    """Format currency values."""
    if currency == 'USD':
        return f"$${format_number(value)}"
    else:
        return f"{format_number(value)} {currency}"