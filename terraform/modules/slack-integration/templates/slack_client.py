"""
Slack client utilities for Lambda functions.
Provides simplified interface for sending messages to Slack channels.
"""

import json
import boto3
import requests
from typing import Dict, Any, Optional, List
from datetime import datetime


class SlackClient:
    """Simplified Slack client for webhook-based messaging."""
    
    def __init__(self, webhook_secret_name: str, region: str = None):
        """
        Initialize Slack client with webhook secret from AWS Secrets Manager.
        
        Args:
            webhook_secret_name: Name of the secret in AWS Secrets Manager
            region: AWS region (uses default if not specified)
        """
        self.webhook_secret_name = webhook_secret_name
        self.secrets_client = boto3.client('secretsmanager', region_name=region)
        self._webhook_url = None
    
    def _get_webhook_url(self) -> str:
        """Get webhook URL from AWS Secrets Manager."""
        if self._webhook_url is None:
            try:
                response = self.secrets_client.get_secret_value(
                    SecretId=self.webhook_secret_name
                )
                self._webhook_url = response['SecretString']
            except Exception as e:
                raise Exception(f"Failed to retrieve Slack webhook URL: {str(e)}")
        
        return self._webhook_url
    
    def send_message(self, 
                    text: str,
                    channel: str = None,
                    username: str = "Analytics Bot",
                    icon_emoji: str = ":chart_with_upwards_trend:",
                    attachments: List[Dict] = None) -> bool:
        """
        Send a simple text message to Slack.
        
        Args:
            text: Message text
            channel: Slack channel (optional, uses webhook default)
            username: Bot username
            icon_emoji: Bot icon emoji
            attachments: Message attachments
            
        Returns:
            bool: True if message sent successfully
        """
        payload = {
            'text': text,
            'username': username,
            'icon_emoji': icon_emoji
        }
        
        if channel:
            payload['channel'] = channel
        
        if attachments:
            payload['attachments'] = attachments
        
        return self._send_webhook_message(payload)
    
    def send_analytics_result(self,
                            title: str,
                            results: Dict[str, Any],
                            ai_summary: str = None,
                            channel: str = None,
                            color: str = "good") -> bool:
        """
        Send formatted analytics results to Slack.
        
        Args:
            title: Message title
            results: Analytics results dictionary
            ai_summary: AI-generated summary (optional)
            channel: Slack channel (optional)
            color: Attachment color
            
        Returns:
            bool: True if message sent successfully
        """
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
                'value': self._format_number(metadata['rows']),
                'short': True
            })
        
        # Add summary statistics if available
        if 'total_revenue' in results:
            fields.append({
                'title': 'Total Revenue',
                'value': self._format_currency(results['total_revenue']),
                'short': True
            })
        
        if 'total_transactions' in results:
            fields.append({
                'title': 'Transactions',
                'value': self._format_number(results['total_transactions']),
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
        
        payload = {
            'username': 'Analytics Bot',
            'icon_emoji': ':chart_with_upwards_trend:',
            'attachments': [attachment]
        }
        
        if channel:
            payload['channel'] = channel
        
        return self._send_webhook_message(payload)
    
    def send_error_notification(self,
                              error_message: str,
                              function_name: str = None,
                              channel: str = None) -> bool:
        """
        Send error notification to Slack.
        
        Args:
            error_message: Error message
            function_name: Name of the function that failed
            channel: Slack channel (optional)
            
        Returns:
            bool: True if message sent successfully
        """
        attachment = {
            'color': 'danger',
            'title': f'Analytics Function Error{f" - {function_name}" if function_name else ""}',
            'text': error_message,
            'footer': 'Data Lake Analytics Workshop',
            'ts': int(datetime.now().timestamp())
        }
        
        payload = {
            'username': 'Analytics Bot',
            'icon_emoji': ':warning:',
            'attachments': [attachment]
        }
        
        if channel:
            payload['channel'] = channel
        
        return self._send_webhook_message(payload)
    
    def _send_webhook_message(self, payload: Dict[str, Any]) -> bool:
        """Send message via webhook."""
        try:
            webhook_url = self._get_webhook_url()
            
            response = requests.post(
                webhook_url,
                json=payload,
                timeout=30,
                headers={'Content-Type': 'application/json'}
            )
            
            response.raise_for_status()
            return True
            
        except Exception as e:
            print(f"Failed to send Slack message: {str(e)}")
            return False
    
    def _format_number(self, value: float) -> str:
        """Format large numbers with appropriate suffixes."""
        if abs(value) >= 1_000_000_000:
            return f"{value / 1_000_000_000:.1f}B"
        elif abs(value) >= 1_000_000:
            return f"{value / 1_000_000:.1f}M"
        elif abs(value) >= 1_000:
            return f"{value / 1_000:.1f}K"
        else:
            return f"{value:,.0f}"
    
    def _format_currency(self, value: float, currency: str = 'USD') -> str:
        """Format currency values."""
        if currency == 'USD':
            return f"${self._format_number(value)}"
        else:
            return f"{self._format_number(value)} {currency}"


# Convenience function for simple usage
def send_slack_message(webhook_secret_name: str, 
                      message: str, 
                      channel: str = None,
                      region: str = None) -> bool:
    """
    Send a simple message to Slack.
    
    Args:
        webhook_secret_name: AWS Secrets Manager secret name
        message: Message text
        channel: Slack channel (optional)
        region: AWS region (optional)
        
    Returns:
        bool: True if successful
    """
    client = SlackClient(webhook_secret_name, region)
    return client.send_message(message, channel)