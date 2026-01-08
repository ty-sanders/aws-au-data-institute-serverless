"""
Category Summary - Simple Student Example

This is a simple example showing how to use the analyze() function.
It calculates basic statistics for each product category.

Author: Workshop Example
"""

import polars as pl


def analyze(df: pl.DataFrame, params: dict) -> pl.DataFrame:
    """
    Calculate summary statistics by product category.
    
    Parameters:
        region (optional): Filter to specific region
        top_n (optional): Limit to top N categories (default: all)
    """
    
    # Filter by region if specified
    region = params.get("region")
    if region:
        df = df.filter(pl.col("region") == region)
    
    # Calculate category statistics
    result = df.group_by("category").agg([
        pl.col("amount").sum().alias("total_revenue"),
        pl.col("amount").mean().alias("avg_transaction"),
        pl.col("amount").count().alias("num_transactions"),
        pl.col("customer_id").n_unique().alias("unique_customers"),
        pl.col("product_id").n_unique().alias("unique_products"),
    ]).sort("total_revenue", descending=True)
    
    # Limit results if top_n specified
    top_n = params.get("top_n")
    if top_n:
        result = result.head(int(top_n))
    
    return result


# Local testing
if __name__ == "__main__":
    from datetime import datetime, timedelta
    import random
    
    print("Testing Category Summary...")
    
    # Generate sample data
    regions = ['us-east', 'us-west', 'us-central', 'us-south']
    categories = ['Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports']
    
    data = []
    for _ in range(1000):
        data.append({
            'timestamp': datetime.now() - timedelta(days=random.randint(0, 365)),
            'customer_id': f'CUST_{random.randint(1, 200):06d}',
            'product_id': f'PROD_{random.randint(1000, 9999)}',
            'amount': round(random.uniform(10, 500), 2),
            'region': random.choice(regions),
            'category': random.choice(categories)
        })
    
    df = pl.DataFrame(data)
    
    # Test 1: All categories
    print("\nAll categories:")
    print(analyze(df, {}))
    
    # Test 2: Top 3 categories
    print("\nTop 3 categories:")
    print(analyze(df, {"top_n": 3}))
    
    # Test 3: Specific region
    print("\nUS-East only:")
    print(analyze(df, {"region": "us-east"}))
