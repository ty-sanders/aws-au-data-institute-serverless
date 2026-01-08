"""
Performance optimization utilities for Lambda functions.
Provides cold start monitoring, memory tracking, and execution profiling.
"""

import os
import time
import json
import logging
from typing import Dict, Any, Optional
from functools import wraps
import psutil

# Configure logging
logger = logging.getLogger(__name__)

class PerformanceMonitor:
    """Monitor Lambda function performance metrics."""
    
    def __init__(self):
        self.start_time = time.time()
        self.invocation_count = 0
        self.total_execution_time = 0.0
        self.memory_usage_samples = []
        
    def start_invocation(self) -> Dict[str, Any]:
        """Start monitoring a new invocation."""
        self.invocation_count += 1
        invocation_start = time.time()
        
        # Check if this is a cold start
        cold_start = self.invocation_count == 1
        
        # Get memory info
        memory_info = self._get_memory_info()
        
        return {
            'invocation_id': self.invocation_count,
            'start_time': invocation_start,
            'cold_start': cold_start,
            'memory_info': memory_info
        }
    
    def end_invocation(self, invocation_data: Dict[str, Any]) -> Dict[str, Any]:
        """End monitoring and return performance metrics."""
        end_time = time.time()
        execution_time = end_time - invocation_data['start_time']
        self.total_execution_time += execution_time
        
        # Sample memory usage
        final_memory = self._get_memory_info()
        self.memory_usage_samples.append(final_memory)
        
        # Calculate metrics
        avg_execution_time = self.total_execution_time / self.invocation_count
        
        return {
            'execution_time_ms': execution_time * 1000,
            'invocation_count': self.invocation_count,
            'average_execution_time_ms': avg_execution_time * 1000,
            'cold_start': invocation_data['cold_start'],
            'memory_usage': {
                'initial': invocation_data['memory_info'],
                'final': final_memory,
                'peak_rss_mb': max(self.memory_usage_samples, key=lambda x: x['rss_mb'])['rss_mb']
            },
            'lambda_memory_limit_mb': int(os.environ.get('LAMBDA_MEMORY_SIZE', '128'))
        }
    
    def _get_memory_info(self) -> Dict[str, float]:
        """Get current memory usage information."""
        try:
            process = psutil.Process()
            memory_info = process.memory_info()
            
            return {
                'rss_mb': memory_info.rss / 1024 / 1024,  # Resident Set Size
                'vms_mb': memory_info.vms / 1024 / 1024,  # Virtual Memory Size
                'percent': process.memory_percent()
            }
        except Exception as e:
            logger.warning(f"Failed to get memory info: {e}")
            return {'rss_mb': 0, 'vms_mb': 0, 'percent': 0}

# Global performance monitor instance
performance_monitor = PerformanceMonitor()

def monitor_performance(func):
    """Decorator to monitor function performance."""
    @wraps(func)
    def wrapper(*args, **kwargs):
        # Start monitoring
        invocation_data = performance_monitor.start_invocation()
        
        try:
            # Execute function
            result = func(*args, **kwargs)
            
            # End monitoring and add metrics to result
            metrics = performance_monitor.end_invocation(invocation_data)
            
            # Add performance metrics to result if it's a dict
            if isinstance(result, dict):
                result['performance_metrics'] = metrics
            else:
                # If result is not a dict, wrap it
                result = {
                    'result': result,
                    'performance_metrics': metrics
                }
            
            # Log performance metrics
            logger.info(f"Performance metrics: {json.dumps(metrics, indent=2)}")
            
            return result
            
        except Exception as e:
            # Still record metrics on error
            metrics = performance_monitor.end_invocation(invocation_data)
            metrics['error'] = str(e)
            
            logger.error(f"Function failed with metrics: {json.dumps(metrics, indent=2)}")
            raise
    
    return wrapper

def optimize_cold_start():
    """Perform cold start optimizations."""
    try:
        # Pre-import heavy modules
        import polars as pl
        import boto3
        import json
        
        # Pre-initialize AWS clients with connection pooling
        session = boto3.Session()
        
        # Warm up the session
        _ = session.get_available_regions('s3')
        
        logger.info("Cold start optimizations completed")
        
    except Exception as e:
        logger.warning(f"Cold start optimization failed: {e}")

def log_environment_info():
    """Log environment information for debugging."""
    env_info = {
        'aws_region': os.environ.get('AWS_REGION', 'unknown'),
        'function_name': os.environ.get('AWS_LAMBDA_FUNCTION_NAME', 'unknown'),
        'function_version': os.environ.get('AWS_LAMBDA_FUNCTION_VERSION', 'unknown'),
        'memory_size': os.environ.get('AWS_LAMBDA_FUNCTION_MEMORY_SIZE', 'unknown'),
        'runtime': os.environ.get('RUNTIME', 'unknown'),
        'log_level': os.environ.get('LOG_LEVEL', 'INFO'),
        'python_version': os.environ.get('AWS_EXECUTION_ENV', 'unknown')
    }
    
    logger.info(f"Environment info: {json.dumps(env_info, indent=2)}")

def setup_performance_logging():
    """Setup performance-optimized logging."""
    log_level = os.environ.get('LOG_LEVEL', 'INFO').upper()
    
    # Configure root logger
    logging.basicConfig(
        level=getattr(logging, log_level),
        format='%(asctime)s - %(name)s - %(levelname)s - %(message)s',
        force=True
    )
    
    # Reduce noise from AWS SDK
    logging.getLogger('boto3').setLevel(logging.WARNING)
    logging.getLogger('botocore').setLevel(logging.WARNING)
    logging.getLogger('urllib3').setLevel(logging.WARNING)

# Initialize performance optimizations on module import
if os.environ.get('ENABLE_PERFORMANCE_MONITORING', 'false').lower() == 'true':
    setup_performance_logging()
    log_environment_info()
    
    # Only run cold start optimizations on actual cold starts
    if performance_monitor.invocation_count == 0:
        optimize_cold_start()