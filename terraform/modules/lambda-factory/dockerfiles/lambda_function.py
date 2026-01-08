import json
import subprocess
import os
import sys

def lambda_handler(event, context):
    """
    Python wrapper that calls R script for workshop demonstration
    """
    try:
        # Run R script
        result = subprocess.run(['R', '--slave', '-f', '/var/task/run_r_analysis.R'], 
                              capture_output=True, text=True, timeout=300)
        
        if result.returncode != 0:
            return {
                'statusCode': 500,
                'body': json.dumps({
                    'error': 'R script execution failed',
                    'stderr': result.stderr,
                    'stdout': result.stdout
                })
            }
        
        # Parse R output (last JSON in stdout)
        lines = result.stdout.strip().split('\n')
        json_output = None
        for line in reversed(lines):
            line = line.strip()
            if line.startswith('{') and line.endswith('}'):
                try:
                    json_output = json.loads(line)
                    break
                except:
                    continue
        
        if json_output is None:
            # If no JSON found, return the raw output
            return {
                'statusCode': 200,
                'body': json.dumps({
                    'message': 'R script completed',
                    'output': result.stdout,
                    'analysis_type': 'r_workshop_demo'
                })
            }
        
        return {
            'statusCode': 200,
            'body': json.dumps(json_output)
        }
        
    except subprocess.TimeoutExpired:
        return {
            'statusCode': 500,
            'body': json.dumps({'error': 'R script execution timed out'})
        }
    except Exception as e:
        return {
            'statusCode': 500,
            'body': json.dumps({'error': str(e)})
        }