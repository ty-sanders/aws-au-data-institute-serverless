"""
Sales Analysis Function

Analyzes e-commerce sales data by region and time period, providing insights into
revenue trends, top-performing products, and regional performance metrics.
"""

import polars as pl
from datetime import datetime, timedelta
import sys
import os

# Add utils to path for local testing
sys.path.append(os.path.join(os.path.dirname(__file__), '..', '..', 'terraform', 'modules', 'lambda-factory', 'dockerfiles', 'utils'))

try:
    from data_utils import *
    from formatting_utils import *
except ImportError:
    # Fallback for local testing
    pass


def handler(event, handler_context):
    """
    Main handler function for sales analysis.
    
    Args:
        event: Lambda event containing query parameters
        handler_context: Handler context with AWS integration methods
        
    Returns:
        pl.DataFrame: Analysis results with sales metrics by region and category
    """
    
    # Log start of analysis
    handler_context.log('INFO', 'Starting sales analysis', event=event)
    
    # Extract parameters from event
    date_filter = event.get('date_filter', {})
    start_date = date_filter.get('start_date')
    end_date = date_filter.get('end_date')
    regions = event.get('regions', [])  # Empty list means all regions
    
    # Load sample dataset from S3
    df = handler_context.get_s3_data("raw/sample-dataset/")
    
    handler_context.log('INFO', f'Loaded {len(df)} transactions for analysis')
    
    # Apply date filters if specified
    if start_date or end_date:
        if start_date:
            df = df.filter(pl.col("timestamp") >= pl.lit(start_date).str.to_datetime())
        if end_date:
            df = df.filter(pl.col("timestamp") <= pl.lit(end_date).str.to_datetime())
        handler_context.log('INFO', f'After date filtering: {len(df)} transactions')
    
    # Apply region filters if specified
    if regions:
        df = df.filter(pl.col("region").is_in(regions))
        handler_context.log('INFO', f'After region filtering: {len(df)} transactions')
    
    # Add time-based features for analysis
    df = df.with_columns([
        pl.col("timestamp").dt.year().alias("year"),
        pl.col("timestamp").dt.month().alias("month"),
        pl.col("timestamp").dt.quarter().alias("quarter"),
        pl.col("timestamp").dt.weekday().alias("weekday")
    ])
    
    # Perform comprehensive sales analysis
    
    # 1. Revenue by region and category
    regional_analysis = df.group_by(["region", "category"]).agg([
        pl.col("amount").sum().alias("total_revenue"),
        pl.col("amount").count().alias("transaction_count"),
        pl.col("amount").mean().alias("avg_transaction_amount"),
        pl.col("customer_id").n_unique().alias("unique_customers"),
        pl.col("product_id").n_unique().alias("unique_products")
    ]).sort(["region", "total_revenue"], descending=[False, True])
    
    # 2. Monthly revenue trends
    monthly_trends = df.group_by(["year", "month"]).agg([
        pl.col("amount").sum().alias("monthly_revenue"),
        pl.col("amount").count().alias("monthly_transactions"),
        pl.col("customer_id").n_unique().alias("monthly_customers")
    ]).sort(["year", "month"])
    
    # 3. Top performing products by revenue
    product_performance = df.group_by(["product_id", "category"]).agg([
        pl.col("amount").sum().alias("product_revenue"),
        pl.col("amount").count().alias("product_sales"),
        pl.col("region").n_unique().alias("regions_sold")
    ]).sort("product_revenue", descending=True).head(20)
    
    # 4. Regional performance comparison
    regional_summary = df.group_by("region").agg([
        pl.col("amount").sum().alias("region_revenue"),
        pl.col("amount").mean().alias("avg_transaction"),
        pl.col("customer_id").n_unique().alias("unique_customers"),
        pl.col("category").mode().first().alias("top_category")
    ])
    
    # Calculate revenue share percentage
    total_revenue = regional_summary.select(pl.col("region_revenue").sum()).item()
    regional_summary = regional_summary.with_columns([
        (pl.col("region_revenue") / total_revenue * 100).alias("revenue_share_pct")
    ]).sort("region_revenue", descending=True)
    
    # Prepare main results with metadata
    main_results = regional_analysis.with_columns([
        pl.lit("sales_analysis").alias("analysis_type"),
        pl.lit(datetime.now().isoformat()).alias("analysis_timestamp")
    ])
    
    # Save detailed results to S3
    try:
        handler_context.save_results(monthly_trends, "sales-analysis/monthly_trends.parquet")
        handler_context.save_results(product_performance, "sales-analysis/product_performance.parquet")
        handler_context.save_results(regional_summary, "sales-analysis/regional_summary.parquet")
        handler_context.log('INFO', 'Detailed analysis results saved to S3')
    except Exception as e:
        handler_context.log('WARNING', f'Failed to save detailed results: {str(e)}')
    
    # Log summary statistics
    total_revenue_amount = df.select(pl.col("amount").sum()).item()
    total_transactions = len(df)
    unique_customers = df.select(pl.col("customer_id").n_unique()).item()
    
    handler_context.log('INFO', 'Sales analysis completed', 
                       total_revenue=total_revenue_amount,
                       total_transactions=total_transactions,
                       unique_customers=unique_customers,
                       regions_analyzed=len(regional_analysis.select(pl.col("region").unique())),
                       categories_analyzed=len(regional_analysis.select(pl.col("category").unique())))
    
    # Return Polars DataFrame
    return main_results


# For local testing
if __name__ == "__main__":
    # Mock handler context for local testing
    class MockContext:
        def get_s3_data(self, path):
            # For local testing, generate sample data
            import random
            from datetime import datetime, timedelta
            
            # Generate sample data similar to the real dataset
            regions = ['us-east', 'us-west', 'us-central', 'us-south']
            categories = ['Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports']
            
            data = []
            for i in range(1000):
                data.append({
                    'timestamp': datetime.now() - timedelta(days=random.randint(0, 365)),
                    'customer_id': f'CUST_{random.randint(1, 500):06d}',
                    'product_id': f'PROD_{random.randint(1000, 9999)}',
                    'amount': round(random.uniform(10, 500), 2),
                    'region': random.choice(regions),
                    'category': random.choice(categories)
                })
            
            return pl.DataFrame(data)
        
        def save_results(self, df, path):
            print(f"Would save {len(df)} rows to {path}")
        
        def log(self, level, message, **kwargs):
            print(f"[{level}] {message} {kwargs}")
    
    # Test the function
    test_event = {
        'date_filter': {},
        'regions': []
    }
    
    mock_context = MockContext()
    result = handler(test_event, mock_context)
    print("\nSample Results:")
    print(result.head(5) if hasattr(result, 'head') else result)