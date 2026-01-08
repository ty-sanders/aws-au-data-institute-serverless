#!/usr/bin/env python3
"""
Final Checkpoint Script for Data Lake Analytics Workshop

This script performs comprehensive validation of the complete workshop system,
ensuring all components are working together and the workshop is ready for participants.
"""

import json
import subprocess
import sys
import os
from pathlib import Path
from datetime import datetime
from typing import Dict, List, Any, Tuple
import logging

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

class FinalCheckpoint:
    """Final checkpoint validation for the workshop."""
    
    def __init__(self, aws_profile: str = "ros-sandbox", terraform_dir: str = "terraform"):
        """Initialize the checkpoint validator."""
        self.aws_profile = aws_profile
        self.terraform_dir = Path(terraform_dir)
        self.project_root = Path.cwd()
        
        # Validation results
        self.validation_results = {
            'infrastructure': [],
            'functionality': [],
            'performance': [],
            'security': [],
            'documentation': []
        }
        
        self.start_time = datetime.utcnow()
    
    def run_command(self, command: List[str], cwd: Path = None) -> Tuple[bool, str, str]:
        """Run a shell command and return success, stdout, stderr."""
        try:
            result = subprocess.run(
                command,
                cwd=cwd or self.project_root,
                capture_output=True,
                text=True,
                timeout=300  # 5 minute timeout
            )
            return result.returncode == 0, result.stdout, result.stderr
        except subprocess.TimeoutExpired:
            return False, "", "Command timed out"
        except Exception as e:
            return False, "", str(e)
    
    def log_result(self, category: str, test_name: str, success: bool, message: str, details: Dict = None):
        """Log a validation result."""
        result = {
            'test_name': test_name,
            'success': success,
            'message': message,
            'timestamp': datetime.utcnow().isoformat(),
            'details': details or {}
        }
        
        self.validation_results[category].append(result)
        
        status = "✅ PASS" if success else "❌ FAIL"
        logger.info(f"{status} [{category.upper()}] {test_name}: {message}")
    
    def validate_infrastructure(self) -> bool:
        """Validate infrastructure deployment."""
        logger.info("🏗️  Validating infrastructure deployment...")
        
        # Check Terraform directory exists
        if not self.terraform_dir.exists():
            self.log_result('infrastructure', 'Terraform Directory', False, 
                          f"Terraform directory not found: {self.terraform_dir}")
            return False
        
        # Check Terraform state
        success, stdout, stderr = self.run_command(['terraform', 'show'], self.terraform_dir)
        if not success:
            self.log_result('infrastructure', 'Terraform State', False, 
                          f"Terraform state invalid: {stderr}")
            return False
        
        self.log_result('infrastructure', 'Terraform State', True, "Terraform state is valid")
        
        # Get Terraform outputs
        success, stdout, stderr = self.run_command(['terraform', 'output', '-json'], self.terraform_dir)
        if not success:
            self.log_result('infrastructure', 'Terraform Outputs', False, 
                          f"Failed to get outputs: {stderr}")
            return False
        
        try:
            outputs = json.loads(stdout)
            self.terraform_outputs = outputs
            
            # Validate key outputs exist
            required_outputs = [
                'data_lake_bucket_name',
                'lambda_function_names',
                'bedrock_agent_id',
                'slack_webhook_secret_name'
            ]
            
            missing_outputs = []
            for output in required_outputs:
                if output not in outputs:
                    missing_outputs.append(output)
            
            if missing_outputs:
                self.log_result('infrastructure', 'Required Outputs', False, 
                              f"Missing outputs: {', '.join(missing_outputs)}")
                return False
            
            self.log_result('infrastructure', 'Terraform Outputs', True, 
                          f"All required outputs present ({len(outputs)} total)")
            
        except json.JSONDecodeError as e:
            self.log_result('infrastructure', 'Terraform Outputs', False, 
                          f"Invalid JSON in outputs: {e}")
            return False
        
        # Run deployment validation script
        validation_script = self.project_root / "scripts" / "validate_deployment.sh"
        if validation_script.exists():
            success, stdout, stderr = self.run_command([
                'bash', str(validation_script), 
                '--profile', self.aws_profile,
                '--terraform-dir', str(self.terraform_dir)
            ])
            
            if success:
                self.log_result('infrastructure', 'Deployment Validation', True, 
                              "Deployment validation script passed")
            else:
                self.log_result('infrastructure', 'Deployment Validation', False, 
                              f"Deployment validation failed: {stderr}")
        
        return True
    
    def validate_functionality(self) -> bool:
        """Validate system functionality."""
        logger.info("⚙️  Validating system functionality...")
        
        # Run integration tests
        integration_script = self.project_root / "scripts" / "integration_test.py"
        if integration_script.exists():
            success, stdout, stderr = self.run_command([
                'python', str(integration_script),
                '--profile', self.aws_profile,
                '--output', '/tmp/integration_results.json'
            ])
            
            if success:
                # Parse integration test results
                try:
                    with open('/tmp/integration_results.json', 'r') as f:
                        results = json.load(f)
                    
                    summary = results['summary']
                    success_rate = summary['success_rate']
                    
                    if success_rate >= 80:  # 80% pass rate threshold
                        self.log_result('functionality', 'Integration Tests', True, 
                                      f"Integration tests passed ({success_rate:.1f}% success rate)",
                                      {'test_results': summary})
                    else:
                        self.log_result('functionality', 'Integration Tests', False, 
                                      f"Integration tests failed ({success_rate:.1f}% success rate)",
                                      {'test_results': summary})
                        return False
                        
                except Exception as e:
                    self.log_result('functionality', 'Integration Tests', False, 
                                  f"Failed to parse integration results: {e}")
                    return False
            else:
                self.log_result('functionality', 'Integration Tests', False, 
                              f"Integration tests failed: {stderr}")
                return False
        else:
            self.log_result('functionality', 'Integration Tests', False, 
                          "Integration test script not found")
            return False
        
        # Test sample data generation
        sample_script = self.project_root / "scripts" / "generate_sample_data.py"
        if sample_script.exists():
            success, stdout, stderr = self.run_command([
                'python', str(sample_script),
                '--output-dir', '/tmp/test_data',
                '--transactions-per-partition', '100'
            ])
            
            if success:
                self.log_result('functionality', 'Sample Data Generation', True, 
                              "Sample data generation successful")
            else:
                self.log_result('functionality', 'Sample Data Generation', False, 
                              f"Sample data generation failed: {stderr}")
        
        return True
    
    def validate_performance(self) -> bool:
        """Validate performance optimizations."""
        logger.info("🚀 Validating performance optimizations...")
        
        # Check container optimizations
        dockerfiles = [
            self.project_root / "terraform" / "modules" / "lambda-factory" / "dockerfiles" / "Dockerfile.python",
            self.project_root / "terraform" / "modules" / "lambda-factory" / "dockerfiles" / "Dockerfile.r"
        ]
        
        optimization_features = [
            "multi-stage",  # Multi-stage builds
            "cache",        # Caching strategies
            "COPY --from=", # Multi-stage copy
            "pip install --no-cache-dir",  # No cache for smaller images
        ]
        
        for dockerfile in dockerfiles:
            if dockerfile.exists():
                with open(dockerfile, 'r') as f:
                    content = f.read()
                
                found_optimizations = []
                for feature in optimization_features:
                    if feature.lower() in content.lower():
                        found_optimizations.append(feature)
                
                if len(found_optimizations) >= 2:  # At least 2 optimizations
                    self.log_result('performance', f'Container Optimizations - {dockerfile.name}', True, 
                                  f"Found optimizations: {', '.join(found_optimizations)}")
                else:
                    self.log_result('performance', f'Container Optimizations - {dockerfile.name}', False, 
                                  f"Insufficient optimizations found: {', '.join(found_optimizations)}")
        
        # Check performance monitoring utilities
        perf_utils = self.project_root / "terraform" / "modules" / "lambda-factory" / "dockerfiles" / "utils" / "performance_utils.py"
        if perf_utils.exists():
            self.log_result('performance', 'Performance Monitoring Utils', True, 
                          "Performance monitoring utilities present")
        else:
            self.log_result('performance', 'Performance Monitoring Utils', False, 
                          "Performance monitoring utilities missing")
        
        return True
    
    def validate_security(self) -> bool:
        """Validate security configurations."""
        logger.info("🔒 Validating security configurations...")
        
        # Check .gitignore for sensitive patterns
        gitignore = self.project_root / ".gitignore"
        if gitignore.exists():
            with open(gitignore, 'r') as f:
                gitignore_content = f.read()
            
            required_patterns = [
                "*.secret",
                "*.credentials", 
                "*.key",
                "terraform.tfvars",
                ".env",
                "secrets/"
            ]
            
            missing_patterns = []
            for pattern in required_patterns:
                if pattern not in gitignore_content:
                    missing_patterns.append(pattern)
            
            if not missing_patterns:
                self.log_result('security', 'GitIgnore Security', True, 
                              "All required security patterns in .gitignore")
            else:
                self.log_result('security', 'GitIgnore Security', False, 
                              f"Missing .gitignore patterns: {', '.join(missing_patterns)}")
        
        # Check for hardcoded secrets in code
        success, stdout, stderr = self.run_command([
            'grep', '-r', '-i', 
            '--include=*.py', '--include=*.R', '--include=*.tf',
            '-E', '(password|secret|key|token).*=.*["\'][^"\']{10,}["\']',
            '.'
        ])
        
        # For grep, success means patterns were found (which is bad for security)
        if not success:  # No patterns found is good
            self.log_result('security', 'Hardcoded Secrets Scan', True, 
                          "No hardcoded secrets detected")
        else:
            self.log_result('security', 'Hardcoded Secrets Scan', False, 
                          f"Potential hardcoded secrets found: {stdout[:200]}...")
        
        # Check IAM policies for least privilege
        iam_policies = list(self.project_root.glob("terraform/modules/*/main.tf"))
        least_privilege_indicators = ["Condition", "StringEquals", "StringLike", "Resource"]
        
        for policy_file in iam_policies:
            with open(policy_file, 'r') as f:
                content = f.read()
            
            if "aws_iam_role_policy" in content:
                found_indicators = sum(1 for indicator in least_privilege_indicators if indicator in content)
                
                if found_indicators >= 2:
                    self.log_result('security', f'IAM Least Privilege - {policy_file.parent.name}', True, 
                                  f"Least privilege indicators found: {found_indicators}")
                else:
                    self.log_result('security', f'IAM Least Privilege - {policy_file.parent.name}', False, 
                                  f"Insufficient least privilege indicators: {found_indicators}")
        
        return True
    
    def validate_documentation(self) -> bool:
        """Validate documentation completeness."""
        logger.info("📚 Validating documentation...")
        
        # Check required documentation files
        required_docs = [
            "README.md",
            "docs/WORKSHOP_SETUP.md",
            "docs/TROUBLESHOOTING.md",
            "terraform/modules/lambda-factory/README.md",
            "terraform/modules/data-lake/README.md"
        ]
        
        for doc_path in required_docs:
            doc_file = self.project_root / doc_path
            if doc_file.exists():
                # Check file size (should be substantial)
                file_size = doc_file.stat().st_size
                if file_size > 1000:  # At least 1KB
                    self.log_result('documentation', f'Documentation - {doc_path}', True, 
                                  f"Documentation present ({file_size} bytes)")
                else:
                    self.log_result('documentation', f'Documentation - {doc_path}', False, 
                                  f"Documentation too short ({file_size} bytes)")
            else:
                self.log_result('documentation', f'Documentation - {doc_path}', False, 
                              "Documentation file missing")
        
        # Check for code comments in analytics functions
        analytics_files = list(self.project_root.glob("analytics/**/*.py")) + list(self.project_root.glob("analytics/**/*.R"))
        
        for analytics_file in analytics_files:
            with open(analytics_file, 'r') as f:
                content = f.read()
            
            # Count comment lines
            lines = content.split('\n')
            comment_lines = sum(1 for line in lines if line.strip().startswith('#') or line.strip().startswith('"""'))
            total_lines = len([line for line in lines if line.strip()])
            
            if total_lines > 0:
                comment_ratio = comment_lines / total_lines
                if comment_ratio >= 0.1:  # At least 10% comments
                    self.log_result('documentation', f'Code Comments - {analytics_file.name}', True, 
                                  f"Good comment ratio: {comment_ratio:.1%}")
                else:
                    self.log_result('documentation', f'Code Comments - {analytics_file.name}', False, 
                                  f"Low comment ratio: {comment_ratio:.1%}")
        
        return True
    
    def generate_final_report(self) -> Dict[str, Any]:
        """Generate comprehensive final report."""
        end_time = datetime.utcnow()
        duration = (end_time - self.start_time).total_seconds()
        
        # Calculate statistics
        total_tests = sum(len(results) for results in self.validation_results.values())
        passed_tests = sum(
            sum(1 for result in results if result['success']) 
            for results in self.validation_results.values()
        )
        failed_tests = total_tests - passed_tests
        
        category_stats = {}
        for category, results in self.validation_results.items():
            category_total = len(results)
            category_passed = sum(1 for result in results if result['success'])
            category_stats[category] = {
                'total': category_total,
                'passed': category_passed,
                'failed': category_total - category_passed,
                'success_rate': (category_passed / category_total * 100) if category_total > 0 else 0
            }
        
        # Determine overall status
        overall_success_rate = (passed_tests / total_tests * 100) if total_tests > 0 else 0
        workshop_ready = overall_success_rate >= 85  # 85% threshold for workshop readiness
        
        # Generate recommendations
        recommendations = self.generate_recommendations()
        
        report = {
            'summary': {
                'workshop_ready': workshop_ready,
                'overall_success_rate': overall_success_rate,
                'total_tests': total_tests,
                'passed_tests': passed_tests,
                'failed_tests': failed_tests,
                'duration_seconds': duration,
                'timestamp': end_time.isoformat(),
                'aws_profile': self.aws_profile
            },
            'category_breakdown': category_stats,
            'detailed_results': self.validation_results,
            'recommendations': recommendations,
            'next_steps': self.generate_next_steps(workshop_ready)
        }
        
        return report
    
    def generate_recommendations(self) -> List[str]:
        """Generate recommendations based on validation results."""
        recommendations = []
        
        for category, results in self.validation_results.items():
            failed_results = [result for result in results if not result['success']]
            
            if failed_results:
                if category == 'infrastructure':
                    recommendations.append(f"🏗️  Infrastructure issues detected. Run 'terraform plan' and 'terraform apply' to fix deployment issues.")
                elif category == 'functionality':
                    recommendations.append(f"⚙️  Functionality issues detected. Check Lambda function logs and test individual components.")
                elif category == 'performance':
                    recommendations.append(f"🚀 Performance optimizations missing. Review container Dockerfiles and add caching strategies.")
                elif category == 'security':
                    recommendations.append(f"🔒 Security issues detected. Review IAM policies and check for hardcoded secrets.")
                elif category == 'documentation':
                    recommendations.append(f"📚 Documentation incomplete. Add missing documentation files and improve code comments.")
        
        if not recommendations:
            recommendations.append("🎉 All validations passed! The workshop is ready for participants.")
        
        return recommendations
    
    def generate_next_steps(self, workshop_ready: bool) -> List[str]:
        """Generate next steps based on validation results."""
        if workshop_ready:
            return [
                "✅ Workshop is ready for participants",
                "🎯 Share the workshop setup guide: docs/WORKSHOP_SETUP.md",
                "📊 Monitor the CloudWatch dashboard during the workshop",
                "🆘 Keep the troubleshooting guide handy: docs/TROUBLESHOOTING.md",
                "🔄 Run periodic health checks during the workshop"
            ]
        else:
            return [
                "❌ Workshop is not ready - address failed validations first",
                "🔧 Fix infrastructure and functionality issues",
                "🧪 Re-run validation after fixes: python scripts/final_checkpoint.py",
                "📋 Review detailed validation results for specific issues",
                "🆘 Consult troubleshooting guide: docs/TROUBLESHOOTING.md"
            ]
    
    def run_final_checkpoint(self) -> Dict[str, Any]:
        """Run complete final checkpoint validation."""
        logger.info("🎯 Starting final checkpoint validation for Data Lake Analytics Workshop")
        logger.info(f"AWS Profile: {self.aws_profile}")
        logger.info(f"Terraform Directory: {self.terraform_dir}")
        logger.info("=" * 80)
        
        # Run all validations
        validations = [
            ('infrastructure', self.validate_infrastructure),
            ('functionality', self.validate_functionality),
            ('performance', self.validate_performance),
            ('security', self.validate_security),
            ('documentation', self.validate_documentation)
        ]
        
        for category, validation_func in validations:
            try:
                validation_func()
            except Exception as e:
                self.log_result(category, 'Validation Error', False, f"Validation failed: {str(e)}")
                logger.exception(f"Error in {category} validation")
        
        # Generate and return final report
        return self.generate_final_report()


def main():
    """Main function for final checkpoint validation."""
    import argparse
    
    parser = argparse.ArgumentParser(description='Run final checkpoint validation for Data Lake Analytics Workshop')
    parser.add_argument('--profile', default='ros-sandbox', help='AWS profile to use')
    parser.add_argument('--terraform-dir', default='terraform', help='Terraform directory')
    parser.add_argument('--output', help='Output file for validation report (JSON)')
    parser.add_argument('--verbose', action='store_true', help='Enable verbose logging')
    
    args = parser.parse_args()
    
    if args.verbose:
        logging.getLogger().setLevel(logging.DEBUG)
    
    # Run final checkpoint
    checkpoint = FinalCheckpoint(aws_profile=args.profile, terraform_dir=args.terraform_dir)
    report = checkpoint.run_final_checkpoint()
    
    # Print summary
    summary = report['summary']
    print(f"\n{'='*80}")
    print(f"🎯 FINAL CHECKPOINT REPORT")
    print(f"{'='*80}")
    print(f"Workshop Ready: {'✅ YES' if summary['workshop_ready'] else '❌ NO'}")
    print(f"Overall Success Rate: {summary['overall_success_rate']:.1f}%")
    print(f"Total Tests: {summary['total_tests']}")
    print(f"Passed: {summary['passed_tests']}")
    print(f"Failed: {summary['failed_tests']}")
    print(f"Duration: {summary['duration_seconds']:.1f} seconds")
    
    # Print category breakdown
    print(f"\n📊 CATEGORY BREAKDOWN:")
    for category, stats in report['category_breakdown'].items():
        status = "✅" if stats['success_rate'] >= 80 else "⚠️" if stats['success_rate'] >= 60 else "❌"
        print(f"{status} {category.title()}: {stats['success_rate']:.1f}% ({stats['passed']}/{stats['total']})")
    
    # Print recommendations
    if report['recommendations']:
        print(f"\n💡 RECOMMENDATIONS:")
        for i, rec in enumerate(report['recommendations'], 1):
            print(f"{i}. {rec}")
    
    # Print next steps
    print(f"\n🚀 NEXT STEPS:")
    for i, step in enumerate(report['next_steps'], 1):
        print(f"{i}. {step}")
    
    # Save report if requested
    if args.output:
        with open(args.output, 'w') as f:
            json.dump(report, f, indent=2)
        print(f"\n📄 Detailed report saved to: {args.output}")
    
    print(f"\n{'='*80}")
    
    # Exit with appropriate code
    sys.exit(0 if summary['workshop_ready'] else 1)


if __name__ == '__main__':
    main()