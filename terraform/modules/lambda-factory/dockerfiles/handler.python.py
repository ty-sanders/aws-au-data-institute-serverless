"""
Python Lambda Handler Wrapper for Analytics Functions

This module provides a standardized wrapper for Python analytics functions,
handling AWS integration, error handling, result formatting, and performance monitoring.
"""

import json
import os
import sys
import time
import traceback
from datetime import datetime
from typing import Any, Dict, Optional

import boto3
import polars as pl
from botocore.exceptions import ClientError

# Import performance monitoring utilities
from utils.performance_utils import monitor_performance, performance_monitor

# Import the analytics script
sys.path.append('/var/task')
import analytics_script


class AnalyticsHandler:
    """Wrapper class for analytics function execution with performance monitoring."""
    
    def __init__(self):
        """Initialize the handler with AWS clients and configuration."""
        self.s3_client = boto3.client('s3')
        self.bedrock_client = None
        self.secrets_client = None
        
        # Environment configuration
        self.data_bucket = os.environ.get('DATA_BUCKET_NAME', '')
        self.bedrock_agent_id = os.environ.get('BEDROCK_AGENT_ID', '')
        self.slack_webhook_secret = os.environ.get('SLACK_WEBHOOK_SECRET', '')
        self.log_level = os.environ.get('LOG_LEVEL', 'INFO')
        self.function_name = os.environ.get('FUNCTION_NAME', 'unknown')
        
        # Performance monitoring configuration
        self.enable_performance_monitoring = os.environ.get('ENABLE_PERFORMANCE_MONITORING', 'true').lower() == 'true'
        
        # Initialize optional clients
        if self.bedrock_agent_id:
            self.bedrock_client = boto3.client('bedrock-agent-runtime')
        
        if self.slack_webhook_secret:
            self.secrets_client = boto3.client('secretsmanager')
    
    def log(self, level: str, message: str, **kwargs):
        """Enhanced structured logging with performance context."""
        timestamp = datetime.utcnow().isoformat()
        log_entry = {
            'timestamp': timestamp,
            'level': level,
            'function': self.function_name,
            'message': message,
            'invocation_count': performance_monitor.invocation_count if self.enable_performance_monitoring else None,
            **kwargs
        }
        print(json.dumps(log_entry))
    
    def get_s3_data(self, s3_path: str) -> pl.DataFrame:
        """Load data from S3 using Polars with performance tracking."""
        load_start = time.time()
        
        try:
            self.log('INFO', f'Loading data from S3: {s3_path}')
            
            # Parse S3 path
            if not s3_path.startswith('s3://'):
                s3_path = f's3://{self.data_bucket}/{s3_path}'
            
            # Use Polars to read directly from S3
            df = pl.read_parquet(s3_path)
            
            load_time = (time.time() - load_start) * 1000
            
            self.log('INFO', f'Loaded {len(df)} rows from S3', 
                    rows=len(df), columns=len(df.columns), load_time_ms=load_time)
            
            return df
            
        except Exception as e:
            load_time = (time.time() - load_start) * 1000
            self.log('ERROR', f'Failed to load data from S3: {str(e)}', 
                    s3_path=s3_path, error=str(e), load_time_ms=load_time)
            raise
    
    def save_results(self, df: pl.DataFrame, output_path: str) -> str:
        """Save results to S3 with performance tracking."""
        save_start = time.time()
        
        try:
            # Ensure output path is in processed/ prefix
            if not output_path.startswith('processed/'):
                output_path = f'processed/{output_path}'
            
            self.log('INFO', f'Saving results to S3: {output_path}')
            
            # Convert to bytes and upload
            parquet_bytes = df.write_parquet()
            
            self.s3_client.put_object(
                Bucket=self.data_bucket,
                Key=output_path,
                Body=parquet_bytes,
                ContentType='application/octet-stream'
            )
            
            save_time = (time.time() - save_start) * 1000
            s3_url = f's3://{self.data_bucket}/{output_path}'
            
            self.log('INFO', f'Results saved successfully', 
                    s3_url=s3_url, save_time_ms=save_time, size_bytes=len(parquet_bytes))
            
            return s3_url
            
        except Exception as e:
            save_time = (time.time() - save_start) * 1000
            self.log('ERROR', f'Failed to save results: {str(e)}', 
                    output_path=output_path, error=str(e), save_time_ms=save_time)
            raise
    
    def get_bedrock_summary(self, df: pl.DataFrame) -> Optional[str]:
        """Generate AI summary using Bedrock with performance tracking."""
        if not self.bedrock_client or not self.bedrock_agent_id:
            return None
        
        ai_start = time.time()
        
        try:
            # Prepare data summary for AI
            summary_data = {
                'shape': df.shape,
                'columns': df.columns,
                'dtypes': {col: str(dtype) for col, dtype in zip(df.columns, df.dtypes)},
                'sample_rows': df.head(5).to_dicts(),
                'statistics': {}
            }
            
            # Add basic statistics for numeric columns
            numeric_cols = [col for col, dtype in zip(df.columns, df.dtypes) 
                          if dtype in [pl.Int64, pl.Float64, pl.Int32, pl.Float32]]
            
            for col in numeric_cols:
                try:
                    stats = df.select(pl.col(col).describe()).to_dicts()[0]
                    summary_data['statistics'][col] = stats
                except:
                    pass
            
            # Call Bedrock agent
            response = self.bedrock_client.invoke_agent(
                agentId=self.bedrock_agent_id,
                agentAliasId='TSTALIASID',  # Test alias
                sessionId=f'session-{int(time.time())}',
                inputText=f"Analyze this DataFrame and provide insights: {json.dumps(summary_data)}"
            )
            
            ai_time = (time.time() - ai_start) * 1000
            
            # Extract response text
            if 'completion' in response:
                self.log('INFO', 'Bedrock summary generated', ai_time_ms=ai_time)
                return response['completion']
            
            self.log('INFO', 'Bedrock summary completed', ai_time_ms=ai_time)
            return "AI summary generated successfully"
            
        except Exception as e:
            ai_time = (time.time() - ai_start) * 1000
            self.log('WARNING', f'Failed to generate Bedrock summary: {str(e)}', ai_time_ms=ai_time)
            return None
    
    def send_slack_notification(self, results: Dict[str, Any], ai_summary: Optional[str] = None):
        """Send results to Slack with performance metrics."""
        if not self.secrets_client or not self.slack_webhook_secret:
            return
        
        slack_start = time.time()
        
        try:
            # Get webhook URL from Secrets Manager
            response = self.secrets_client.get_secret_value(
                SecretId=self.slack_webhook_secret
            )
            webhook_url = response['SecretString']
            
            # Include performance metrics in message
            performance_info = ""
            if 'performance_metrics' in results:
                metrics = results['performance_metrics']
                performance_info = f"\n*Performance:* {metrics['execution_time_ms']:.1f}ms"
                if metrics.get('cold_start'):
                    performance_info += " (Cold Start)"
                if 'memory_usage' in metrics:
                    memory_pct = (metrics['memory_usage']['final']['rss_mb'] / metrics['lambda_memory_limit_mb']) * 100
                    performance_info += f", Memory: {memory_pct:.1f}%"
            
            # Format message
            message = {
                'channel': '#slack-lambda-test',
                'username': 'Analytics Bot',
                'attachments': [
                    {
                        'color': 'good',
                        'title': f'Analytics Results: {self.function_name}',
                        'fields': [
                            {
                                'title': 'Execution Time',
                                'value': f"{results['metadata']['execution_time_ms']:.2f}ms",
                                'short': True
                            },
                            {
                                'title': 'Rows Processed',
                                'value': str(results['metadata']['rows']),
                                'short': True
                            }
                        ],
                        'text': (ai_summary or 'Results processed successfully') + performance_info
                    }
                ]
            }
            
            # Send to Slack
            import requests
            response = requests.post(webhook_url, json=message, timeout=10)
            response.raise_for_status()
            
            slack_time = (time.time() - slack_start) * 1000
            self.log('INFO', 'Slack notification sent successfully', slack_time_ms=slack_time)
            
        except Exception as e:
            slack_time = (time.time() - slack_start) * 1000
            self.log('WARNING', f'Failed to send Slack notification: {str(e)}', slack_time_ms=slack_time)
    
    def _extract_params(self, event: Dict[str, Any]) -> Dict[str, Any]:
        """Extract parameters from various event formats."""
        # Handle API Gateway / Function URL format
        if 'body' in event:
            body = event['body']
            if isinstance(body, str):
                try:
                    return json.loads(body)
                except json.JSONDecodeError:
                    return {}
            elif isinstance(body, dict):
                return body
            return {}
        
        # Handle direct invocation format
        # Filter out Lambda metadata keys
        lambda_keys = {'version', 'routeKey', 'rawPath', 'rawQueryString', 
                       'headers', 'requestContext', 'isBase64Encoded'}
        return {k: v for k, v in event.items() if k not in lambda_keys}
    
    @monitor_performance
    def execute_analytics(self, event: Dict[str, Any]) -> Dict[str, Any]:
        """Execute the analytics function with comprehensive performance monitoring.
        
        Supports two function signatures:
        1. New simplified: analyze(df, params) - for student templates
        2. Legacy: handler(event, context) - for existing functions
        """
        start_time = time.time()
        
        try:
            self.log('INFO', 'Starting analytics execution', event=event)
            
            # Check which function signature the script uses
            has_analyze = hasattr(analytics_script, 'analyze')
            has_handler = hasattr(analytics_script, 'handler')
            
            if not has_analyze and not has_handler:
                raise AttributeError(
                    "Analytics script must define either 'analyze(df, params)' or 'handler(event, context)' function"
                )
            
            # Execute using appropriate signature
            if has_analyze:
                # New simplified signature for student templates
                self.log('INFO', 'Using simplified analyze(df, params) signature')
                
                # Load data from S3 automatically
                df = self.get_s3_data("raw/sample-dataset/")
                
                # Extract parameters from event
                params = self._extract_params(event)
                self.log('INFO', f'Extracted parameters: {params}')
                
                # Call the student's analyze function
                result = analytics_script.analyze(df, params)
            else:
                # Legacy signature for existing functions
                self.log('INFO', 'Using legacy handler(event, context) signature')
                result = analytics_script.handler(event, self)
            
            # Ensure result is a Polars DataFrame
            if not isinstance(result, pl.DataFrame):
                raise TypeError("Analytics function must return a Polars DataFrame")
            
            execution_time = (time.time() - start_time) * 1000
            
            # Prepare response
            response = {
                'statusCode': 200,
                'body': {
                    'results': result.to_dicts(),
                    'metadata': {
                        'rows': len(result),
                        'columns': result.columns,
                        'execution_time_ms': execution_time,
                        'function_name': self.function_name,
                        'timestamp': datetime.utcnow().isoformat()
                    }
                }
            }
            
            # Generate AI summary
            ai_summary = self.get_bedrock_summary(result)
            if ai_summary:
                response['body']['ai_summary'] = ai_summary
            
            # Send Slack notification
            self.send_slack_notification(response['body'], ai_summary)
            
            self.log('INFO', 'Analytics execution completed successfully',
                    execution_time_ms=execution_time, rows=len(result))
            
            return response
            
        except Exception as e:
            execution_time = (time.time() - start_time) * 1000
            error_msg = str(e)
            error_trace = traceback.format_exc()
            
            self.log('ERROR', 'Analytics execution failed',
                    error=error_msg, execution_time_ms=execution_time,
                    traceback=error_trace)
            
            return {
                'statusCode': 500,
                'body': {
                    'error': {
                        'type': type(e).__name__,
                        'message': error_msg,
                        'execution_time_ms': execution_time,
                        'function_name': self.function_name,
                        'timestamp': datetime.utcnow().isoformat()
                    }
                }
            }


def main(event, context):
    """Main Lambda handler function with performance monitoring."""
    handler = AnalyticsHandler()
    return handler.execute_analytics(event)