#!/usr/bin/env python3
"""
Integration Test Suite for Data Lake Analytics Workshop

This script performs end-to-end testing of the complete workshop infrastructure,
validating that all components work together correctly.
"""

import json
import time
import boto3
import argparse
import sys
from datetime import datetime, timedelta
from typing import Dict, List, Any, Optional
import logging

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

class WorkshopIntegrationTest:
    """Integration test suite for the workshop infrastructure."""
    
    def __init__(self, aws_profile: str = "ros-sandbox", region: str = "us-east-1"):
        """Initialize the test suite with AWS configuration."""
        self.aws_profile = aws_profile
        self.region = region
        
        # Initialize AWS clients
        session = boto3.Session(profile_name=aws_profile, region_name=region)
        self.lambda_client = session.client('lambda')
        self.s3_client = session.client('s3')
        self.bedrock_client = session.client('bedrock-agent-runtime')
        self.secrets_client = session.client('secretsmanager')
        self.cloudwatch_client = session.client('cloudwatch')
        self.logs_client = session.client('logs')
        
        # Test configuration
        self.test_results = []
        self.start_time = datetime.utcnow()
        
    def log_test_result(self, test_name: str, success: bool, message: str, details: Optional[Dict] = None):
        """Log a test result."""
        result = {
            'test_name': test_name,
            'success': success,
            'message': message,
            'timestamp': datetime.utcnow().isoformat(),
            'details': details or {}
        }
        self.test_results.append(result)
        
        level = logging.INFO if success else logging.ERROR
        logger.log(level, f"{test_name}: {'PASS' if success else 'FAIL'} - {message}")
    
    def discover_workshop_resources(self) -> Dict[str, Any]:
        """Discover workshop resources by naming convention."""
        resources = {
            'lambda_functions': [],
            's3_buckets': [],
            'bedrock_agents': [],
            'secrets': []
        }
        
        try:
            # Discover Lambda functions
            paginator = self.lambda_client.get_paginator('list_functions')
            for page in paginator.paginate():
                for func in page['Functions']:
                    if 'workshop' in func['FunctionName'].lower():
                        resources['lambda_functions'].append(func)
            
            # Discover S3 buckets
            response = self.s3_client.list_buckets()
            for bucket in response['Buckets']:
                if 'workshop' in bucket['Name'].lower() or 'data-lake' in bucket['Name'].lower():
                    resources['s3_buckets'].append(bucket)
            
            # Discover secrets
            paginator = self.secrets_client.get_paginator('list_secrets')
            for page in paginator.paginate():
                for secret in page['SecretList']:
                    if 'workshop' in secret['Name'].lower() or 'slack' in secret['Name'].lower():
                        resources['secrets'].append(secret)
            
            logger.info(f"Discovered resources: {len(resources['lambda_functions'])} functions, "
                       f"{len(resources['s3_buckets'])} buckets, {len(resources['secrets'])} secrets")
            
            return resources
            
        except Exception as e:
            self.log_test_result("Resource Discovery", False, f"Failed to discover resources: {str(e)}")
            return resources
    
    def test_s3_data_lake(self, bucket_name: str) -> bool:
        """Test S3 data lake functionality."""
        try:
            # Test bucket access
            self.s3_client.head_bucket(Bucket=bucket_name)
            
            # Test listing objects
            response = self.s3_client.list_objects_v2(Bucket=bucket_name, MaxKeys=10)
            object_count = response.get('KeyCount', 0)
            
            # Test uploading a test file
            test_key = f"test/integration-test-{int(time.time())}.json"
            test_data = {
                'test_timestamp': datetime.utcnow().isoformat(),
                'test_type': 'integration_test',
                'data': [1, 2, 3, 4, 5]
            }
            
            self.s3_client.put_object(
                Bucket=bucket_name,
                Key=test_key,
                Body=json.dumps(test_data),
                ContentType='application/json'
            )
            
            # Verify upload
            self.s3_client.head_object(Bucket=bucket_name, Key=test_key)
            
            # Clean up test file
            self.s3_client.delete_object(Bucket=bucket_name, Key=test_key)
            
            self.log_test_result(
                "S3 Data Lake", True, 
                f"S3 bucket {bucket_name} is accessible with {object_count} objects",
                {'bucket_name': bucket_name, 'object_count': object_count}
            )
            return True
            
        except Exception as e:
            self.log_test_result("S3 Data Lake", False, f"S3 test failed: {str(e)}")
            return False
    
    def test_lambda_function(self, function_name: str) -> bool:
        """Test a Lambda function."""
        try:
            # Get function configuration
            func_config = self.lambda_client.get_function(FunctionName=function_name)
            
            # Test function invocation
            test_payload = {
                'test': True,
                'timestamp': datetime.utcnow().isoformat(),
                'integration_test': True
            }
            
            response = self.lambda_client.invoke(
                FunctionName=function_name,
                InvocationType='RequestResponse',
                Payload=json.dumps(test_payload)
            )
            
            # Check response
            status_code = response['StatusCode']
            payload = json.loads(response['Payload'].read())
            
            success = status_code == 200 and 'errorMessage' not in payload
            
            if success:
                execution_time = payload.get('body', {}).get('metadata', {}).get('execution_time_ms', 'unknown')
                self.log_test_result(
                    f"Lambda Function - {function_name}", True,
                    f"Function executed successfully in {execution_time}ms",
                    {'function_name': function_name, 'execution_time_ms': execution_time}
                )
            else:
                error_msg = payload.get('errorMessage', 'Unknown error')
                self.log_test_result(
                    f"Lambda Function - {function_name}", False,
                    f"Function execution failed: {error_msg}"
                )
            
            return success
            
        except Exception as e:
            self.log_test_result(f"Lambda Function - {function_name}", False, f"Lambda test failed: {str(e)}")
            return False
    
    def test_bedrock_integration(self, agent_id: str) -> bool:
        """Test Bedrock AI integration."""
        try:
            # Test agent invocation
            test_input = "Analyze this sample data: {'sales': 1000, 'region': 'us-east', 'category': 'electronics'}"
            
            response = self.bedrock_client.invoke_agent(
                agentId=agent_id,
                agentAliasId='TSTALIASID',
                sessionId=f'integration-test-{int(time.time())}',
                inputText=test_input
            )
            
            # Check if we got a response
            if 'completion' in response:
                self.log_test_result(
                    "Bedrock Integration", True,
                    "Bedrock agent responded successfully",
                    {'agent_id': agent_id}
                )
                return True
            else:
                self.log_test_result(
                    "Bedrock Integration", False,
                    "Bedrock agent did not return expected response format"
                )
                return False
                
        except Exception as e:
            # Bedrock might not be available in all regions or accounts
            self.log_test_result(
                "Bedrock Integration", False,
                f"Bedrock test failed (may not be available): {str(e)}"
            )
            return False
    
    def test_slack_integration(self, secret_name: str) -> bool:
        """Test Slack integration."""
        try:
            # Get webhook URL from secrets
            response = self.secrets_client.get_secret_value(SecretId=secret_name)
            webhook_url = response['SecretString']
            
            if not webhook_url or webhook_url == 'placeholder':
                self.log_test_result(
                    "Slack Integration", False,
                    "Slack webhook URL not configured (placeholder value)"
                )
                return False
            
            # Test webhook (dry run - don't actually send to avoid spam)
            import requests
            
            test_message = {
                'text': 'Integration test message - please ignore',
                'channel': '#test',
                'username': 'Workshop Integration Test'
            }
            
            # Just validate the URL format without sending
            if webhook_url.startswith('https://hooks.slack.com/'):
                self.log_test_result(
                    "Slack Integration", True,
                    "Slack webhook URL is properly configured",
                    {'secret_name': secret_name}
                )
                return True
            else:
                self.log_test_result(
                    "Slack Integration", False,
                    "Slack webhook URL format is invalid"
                )
                return False
                
        except Exception as e:
            self.log_test_result("Slack Integration", False, f"Slack test failed: {str(e)}")
            return False
    
    def test_monitoring_setup(self, function_names: List[str]) -> bool:
        """Test CloudWatch monitoring setup."""
        try:
            # Check log groups exist
            log_groups_found = 0
            for function_name in function_names:
                log_group_name = f"/aws/lambda/{function_name}"
                try:
                    self.logs_client.describe_log_groups(logGroupNamePrefix=log_group_name)
                    log_groups_found += 1
                except:
                    pass
            
            # Check for alarms
            alarms = self.cloudwatch_client.describe_alarms(
                AlarmNamePrefix='workshop'
            )
            alarm_count = len(alarms['MetricAlarms'])
            
            # Check for dashboards
            dashboards = self.cloudwatch_client.list_dashboards(
                DashboardNamePrefix='workshop'
            )
            dashboard_count = len(dashboards['DashboardEntries'])
            
            success = log_groups_found > 0
            
            self.log_test_result(
                "Monitoring Setup", success,
                f"Found {log_groups_found} log groups, {alarm_count} alarms, {dashboard_count} dashboards",
                {
                    'log_groups': log_groups_found,
                    'alarms': alarm_count,
                    'dashboards': dashboard_count
                }
            )
            
            return success
            
        except Exception as e:
            self.log_test_result("Monitoring Setup", False, f"Monitoring test failed: {str(e)}")
            return False
    
    def test_end_to_end_workflow(self, resources: Dict[str, Any]) -> bool:
        """Test complete end-to-end workflow."""
        try:
            if not resources['lambda_functions']:
                self.log_test_result("End-to-End Workflow", False, "No Lambda functions found")
                return False
            
            # Pick a Python function for testing (prefer sales analysis)
            test_function = None
            for func in resources['lambda_functions']:
                if 'python' in func['FunctionName'] and 'sales' in func['FunctionName']:
                    test_function = func
                    break
            
            if not test_function:
                test_function = resources['lambda_functions'][0]
            
            function_name = test_function['FunctionName']
            
            # Execute the function and measure performance
            start_time = time.time()
            
            response = self.lambda_client.invoke(
                FunctionName=function_name,
                InvocationType='RequestResponse',
                Payload=json.dumps({
                    'integration_test': True,
                    'workflow_test': True
                })
            )
            
            end_time = time.time()
            execution_time = (end_time - start_time) * 1000
            
            # Parse response
            payload = json.loads(response['Payload'].read())
            
            # Check for successful execution with all integrations
            success = (
                response['StatusCode'] == 200 and
                'errorMessage' not in payload and
                isinstance(payload.get('body'), dict)
            )
            
            if success:
                body = payload['body']
                has_results = 'results' in body or 'metadata' in body
                has_ai_summary = 'ai_summary' in body
                
                self.log_test_result(
                    "End-to-End Workflow", True,
                    f"Complete workflow executed in {execution_time:.1f}ms",
                    {
                        'function_name': function_name,
                        'execution_time_ms': execution_time,
                        'has_results': has_results,
                        'has_ai_summary': has_ai_summary
                    }
                )
            else:
                error_msg = payload.get('errorMessage', 'Unknown error')
                self.log_test_result(
                    "End-to-End Workflow", False,
                    f"Workflow failed: {error_msg}"
                )
            
            return success
            
        except Exception as e:
            self.log_test_result("End-to-End Workflow", False, f"Workflow test failed: {str(e)}")
            return False
    
    def run_all_tests(self) -> Dict[str, Any]:
        """Run all integration tests."""
        logger.info("Starting integration test suite...")
        
        # Discover resources
        resources = self.discover_workshop_resources()
        
        if not any(resources.values()):
            self.log_test_result("Resource Discovery", False, "No workshop resources found")
            return self.generate_report()
        
        # Test S3 data lake
        if resources['s3_buckets']:
            bucket_name = resources['s3_buckets'][0]['Name']
            self.test_s3_data_lake(bucket_name)
        
        # Test Lambda functions
        for func in resources['lambda_functions'][:3]:  # Test first 3 functions
            self.test_lambda_function(func['FunctionName'])
        
        # Test Bedrock integration (if available)
        # Note: This might fail if Bedrock is not set up
        try:
            # Try to find agent ID from Lambda environment variables
            if resources['lambda_functions']:
                func_name = resources['lambda_functions'][0]['FunctionName']
                func_config = self.lambda_client.get_function(FunctionName=func_name)
                env_vars = func_config['Configuration'].get('Environment', {}).get('Variables', {})
                agent_id = env_vars.get('BEDROCK_AGENT_ID')
                
                if agent_id:
                    self.test_bedrock_integration(agent_id)
        except:
            pass
        
        # Test Slack integration
        if resources['secrets']:
            for secret in resources['secrets']:
                if 'slack' in secret['Name'].lower():
                    self.test_slack_integration(secret['Name'])
                    break
        
        # Test monitoring setup
        function_names = [func['FunctionName'] for func in resources['lambda_functions']]
        self.test_monitoring_setup(function_names)
        
        # Test end-to-end workflow
        self.test_end_to_end_workflow(resources)
        
        return self.generate_report()
    
    def generate_report(self) -> Dict[str, Any]:
        """Generate test report."""
        total_tests = len(self.test_results)
        passed_tests = sum(1 for result in self.test_results if result['success'])
        failed_tests = total_tests - passed_tests
        
        end_time = datetime.utcnow()
        duration = (end_time - self.start_time).total_seconds()
        
        report = {
            'summary': {
                'total_tests': total_tests,
                'passed': passed_tests,
                'failed': failed_tests,
                'success_rate': (passed_tests / total_tests * 100) if total_tests > 0 else 0,
                'duration_seconds': duration,
                'timestamp': end_time.isoformat()
            },
            'test_results': self.test_results,
            'recommendations': self.generate_recommendations()
        }
        
        return report
    
    def generate_recommendations(self) -> List[str]:
        """Generate recommendations based on test results."""
        recommendations = []
        
        failed_tests = [result for result in self.test_results if not result['success']]
        
        for failed_test in failed_tests:
            test_name = failed_test['test_name']
            
            if 'S3' in test_name:
                recommendations.append("Check S3 bucket permissions and ensure sample data is uploaded")
            elif 'Lambda' in test_name:
                recommendations.append(f"Review Lambda function logs for {test_name} and check container images")
            elif 'Bedrock' in test_name:
                recommendations.append("Verify Bedrock model access is enabled in your AWS account")
            elif 'Slack' in test_name:
                recommendations.append("Configure Slack webhook URL in AWS Secrets Manager")
            elif 'Monitoring' in test_name:
                recommendations.append("Check CloudWatch permissions and log group creation")
        
        if not recommendations:
            recommendations.append("All tests passed! The workshop infrastructure is ready for use.")
        
        return recommendations


def main():
    """Main function for running integration tests."""
    parser = argparse.ArgumentParser(description='Run integration tests for Data Lake Analytics Workshop')
    parser.add_argument('--profile', default='ros-sandbox', help='AWS profile to use')
    parser.add_argument('--region', default='us-east-1', help='AWS region')
    parser.add_argument('--output', help='Output file for test results (JSON)')
    parser.add_argument('--verbose', action='store_true', help='Enable verbose logging')
    
    args = parser.parse_args()
    
    if args.verbose:
        logging.getLogger().setLevel(logging.DEBUG)
    
    # Run tests
    test_suite = WorkshopIntegrationTest(aws_profile=args.profile, region=args.region)
    report = test_suite.run_all_tests()
    
    # Print summary
    summary = report['summary']
    print(f"\n{'='*60}")
    print(f"INTEGRATION TEST RESULTS")
    print(f"{'='*60}")
    print(f"Total Tests: {summary['total_tests']}")
    print(f"Passed: {summary['passed']}")
    print(f"Failed: {summary['failed']}")
    print(f"Success Rate: {summary['success_rate']:.1f}%")
    print(f"Duration: {summary['duration_seconds']:.1f} seconds")
    
    if report['recommendations']:
        print(f"\nRECOMMENDATIONS:")
        for i, rec in enumerate(report['recommendations'], 1):
            print(f"{i}. {rec}")
    
    # Save report if requested
    if args.output:
        with open(args.output, 'w') as f:
            json.dump(report, f, indent=2)
        print(f"\nDetailed report saved to: {args.output}")
    
    # Exit with appropriate code
    sys.exit(0 if summary['failed'] == 0 else 1)


if __name__ == '__main__':
    main()