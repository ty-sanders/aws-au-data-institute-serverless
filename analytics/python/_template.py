"""
================================================================================
STUDENT ANALYTICS TEMPLATE - Python
================================================================================

Copy this file and rename it to create your own analytics function.
Example: cp _template.py my_analysis.py

Your function will be automatically deployed as a Lambda when you push to GitHub!

HOW TO USE:
1. Copy this file: cp _template.py your_analysis_name.py
2. Edit the analyze() function below with your analysis logic
3. Test locally: python your_analysis_name.py
4. Push to GitHub - your function will be auto-deployed!
5. Your function URL will appear in the GitHub Actions output

AVAILABLE DATA COLUMNS:
- timestamp    : datetime  - When the transaction occurred
- customer_id  : string    - Unique customer ID (CUST_XXXXXX)
- product_id   : string    - Unique product ID (PROD_XXXX)
- amount       : float     - Transaction amount in USD
- region       : string    - us-east, us-west, us-central, us-south
- category     : string    - Electronics, Clothing, Home & Garden, Books, Sports, etc.

================================================================================
"""

import polars as pl


def analyze(df: pl.DataFrame, params: dict) -> pl.DataFrame:
    """
    YOUR ANALYSIS FUNCTION - Edit this!
    
    This function receives the transaction data and any parameters you pass
    in your API request. Return a Polars DataFrame with your results.
    
    Args:
        df: Polars DataFrame with ~40,000 transaction records
            Columns: timestamp, customer_id, product_id, amount, region, category
        
        params: Dictionary of parameters from your API request
            Example request: {"region": "us-east", "min_amount": 100}
            Access with: params.get("region"), params.get("min_amount", 0)
    
    Returns:
        Polars DataFrame with your analysis results (will be converted to JSON)
    
    TIPS:
    - Use params.get("key", default) to safely access parameters
    - Filter early to reduce data size: df.filter(pl.col("amount") > 100)
    - Group and aggregate: df.group_by("category").agg(...)
    - Sort results: .sort("column", descending=True)
    """
    
    # =========================================================================
    # EXAMPLE: Sales summary by category
    # Replace this with your own analysis!
    # =========================================================================
    
    # Optional: Filter by region if specified in params
    region = params.get("region")
    if region:
        df = df.filter(pl.col("region") == region)
    
    # Optional: Filter by minimum amount
    min_amount = params.get("min_amount", 0)
    if min_amount > 0:
        df = df.filter(pl.col("amount") >= min_amount)
    
    # Calculate summary statistics by category
    result = df.group_by("category").agg([
        # Total and average sales
        pl.col("amount").sum().alias("total_sales"),
        pl.col("amount").mean().alias("avg_sale"),
        pl.col("amount").count().alias("num_transactions"),
        
        # Customer metrics
        pl.col("customer_id").n_unique().alias("unique_customers"),
        
        # Product metrics
        pl.col("product_id").n_unique().alias("unique_products"),
    ]).sort("total_sales", descending=True)
    
    return result


# =============================================================================
# LOCAL TESTING - Run this file directly to test your analysis
# =============================================================================
# Usage: python your_analysis_name.py
#
# This generates sample data matching the production schema so you can
# test your analysis before deploying.
# =============================================================================

if __name__ == "__main__":
    from datetime import datetime, timedelta
    import random
    
    print("=" * 60)
    print("LOCAL TEST MODE")
    print("=" * 60)
    print("\nGenerating sample data...")
    
    # Generate sample data matching production schema
    regions = ['us-east', 'us-west', 'us-central', 'us-south']
    categories = ['Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports',
                  'Automotive', 'Health', 'Beauty', 'Toys', 'Food']
    
    # Create 1000 sample transactions
    sample_data = []
    for i in range(1000):
        sample_data.append({
            'timestamp': datetime.now() - timedelta(days=random.randint(0, 365)),
            'customer_id': f'CUST_{random.randint(1, 200):06d}',
            'product_id': f'PROD_{random.randint(1000, 9999)}',
            'amount': round(random.uniform(10, 500), 2),
            'region': random.choice(regions),
            'category': random.choice(categories)
        })
    
    df = pl.DataFrame(sample_data)
    print(f"Generated {len(df)} sample transactions\n")
    
    # Test with no parameters
    print("Test 1: No parameters")
    print("-" * 40)
    result = analyze(df, {})
    print(result)
    print()
    
    # Test with region filter
    print("Test 2: Filter by region='us-east'")
    print("-" * 40)
    result = analyze(df, {"region": "us-east"})
    print(result)
    print()
    
    # Test with min_amount filter
    print("Test 3: Filter by min_amount=200")
    print("-" * 40)
    result = analyze(df, {"min_amount": 200})
    print(result)
    print()
    
    print("=" * 60)
    print("All tests passed! Your analysis is ready to deploy.")
    print("Push to GitHub and your function will be live!")
    print("=" * 60)
