"""
Formatting and output utilities for Lambda analytics functions.
"""

import polars as pl
from typing import Dict, Any, List, Optional
from datetime import datetime
import json


def format_currency(value: float, currency: str = 'USD') -> str:
    """Format numeric value as currency."""
    if currency == 'USD':
        return f"${value:,.2f}"
    else:
        return f"{value:,.2f} {currency}"


def format_percentage(value: float, decimal_places: int = 2) -> str:
    """Format numeric value as percentage."""
    return f"{value * 100:.{decimal_places}f}%"


def format_large_number(value: float) -> str:
    """Format large numbers with appropriate suffixes (K, M, B)."""
    if abs(value) >= 1_000_000_000:
        return f"{value / 1_000_000_000:.1f}B"
    elif abs(value) >= 1_000_000:
        return f"{value / 1_000_000:.1f}M"
    elif abs(value) >= 1_000:
        return f"{value / 1_000:.1f}K"
    else:
        return f"{value:.0f}"


def create_slack_message(title: str, 
                        results: Dict[str, Any], 
                        ai_summary: Optional[str] = None,
                        color: str = 'good') -> Dict[str, Any]:
    """Create formatted Slack message for analytics results."""
    fields = []
    
    # Add metadata fields
    metadata = results.get('metadata', {})
    if 'execution_time_ms' in metadata:
        fields.append({
            'title': 'Execution Time',
            'value': f"{metadata['execution_time_ms']:.2f}ms",
            'short': True
        })
    
    if 'rows' in metadata:
        fields.append({
            'title': 'Rows Processed',
            'value': format_large_number(metadata['rows']),
            'short': True
        })
    
    # Add summary statistics if available
    if 'summary_stats' in results:
        stats = results['summary_stats']
        if 'total_revenue' in stats:
            fields.append({
                'title': 'Total Revenue',
                'value': format_currency(stats['total_revenue']),
                'short': True
            })
    
    message = {
        'channel': '#slack-lambda-test',
        'username': 'Analytics Bot',
        'attachments': [
            {
                'color': color,
                'title': title,
                'fields': fields,
                'text': ai_summary or 'Analytics processing completed successfully',
                'footer': 'Data Lake Analytics Workshop',
                'ts': int(datetime.now().timestamp())
            }
        ]
    }
    
    return message


def dataframe_to_summary_table(df: pl.DataFrame, max_rows: int = 10) -> str:
    """Convert DataFrame to formatted summary table string."""
    # Get basic info
    rows, cols = df.shape
    
    summary = f"DataFrame Summary:\n"
    summary += f"Rows: {format_large_number(rows)}, Columns: {cols}\n\n"
    
    # Column information
    summary += "Columns:\n"
    for col, dtype in zip(df.columns, df.dtypes):
        summary += f"  {col}: {dtype}\n"
    
    # Sample data
    if rows > 0:
        summary += f"\nSample Data (first {min(max_rows, rows)} rows):\n"
        sample_df = df.head(max_rows)
        summary += str(sample_df)
    
    return summary


def create_html_table(df: pl.DataFrame, 
                     title: str = "Analytics Results",
                     max_rows: int = 100) -> str:
    """Create HTML table from DataFrame."""
    html = f"""
    <html>
    <head>
        <title>{title}</title>
        <style>
            table {{ border-collapse: collapse; width: 100%; }}
            th, td {{ border: 1px solid #ddd; padding: 8px; text-align: left; }}
            th {{ background-color: #f2f2f2; }}
            .number {{ text-align: right; }}
        </style>
    </head>
    <body>
        <h2>{title}</h2>
        <p>Showing {min(len(df), max_rows)} of {len(df)} rows</p>
        <table>
            <thead>
                <tr>
    """
    
    # Add headers
    for col in df.columns:
        html += f"<th>{col}</th>"
    html += "</tr></thead><tbody>"
    
    # Add data rows
    sample_df = df.head(max_rows)
    for row in sample_df.to_dicts():
        html += "<tr>"
        for col in df.columns:
            value = row[col]
            css_class = "number" if isinstance(value, (int, float)) else ""
            
            # Format values
            if isinstance(value, float):
                if col.lower() in ['amount', 'revenue', 'price', 'cost']:
                    formatted_value = format_currency(value)
                else:
                    formatted_value = f"{value:.2f}"
            else:
                formatted_value = str(value)
            
            html += f'<td class="{css_class}">{formatted_value}</td>'
        html += "</tr>"
    
    html += """
            </tbody>
        </table>
    </body>
    </html>
    """
    
    return html


def create_json_response(data: Any, 
                        status_code: int = 200,
                        headers: Optional[Dict[str, str]] = None) -> Dict[str, Any]:
    """Create standardized JSON response for API Gateway."""
    response = {
        'statusCode': status_code,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Headers': 'Content-Type',
            'Access-Control-Allow-Methods': 'GET,POST,OPTIONS'
        },
        'body': json.dumps(data, default=str)
    }
    
    if headers:
        response['headers'].update(headers)
    
    return response


def truncate_text(text: str, max_length: int = 1000, suffix: str = "...") -> str:
    """Truncate text to specified length with suffix."""
    if len(text) <= max_length:
        return text
    return text[:max_length - len(suffix)] + suffix


def format_duration(milliseconds: float) -> str:
    """Format duration in milliseconds to human-readable string."""
    if milliseconds < 1000:
        return f"{milliseconds:.0f}ms"
    elif milliseconds < 60000:
        return f"{milliseconds / 1000:.1f}s"
    else:
        minutes = int(milliseconds / 60000)
        seconds = (milliseconds % 60000) / 1000
        return f"{minutes}m {seconds:.1f}s"