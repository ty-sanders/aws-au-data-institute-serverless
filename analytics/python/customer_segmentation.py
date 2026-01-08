"""
Customer Segmentation Function

Performs demographic analysis and behavioral segmentation of customers based on
purchase patterns, lifetime value, and engagement metrics.

Updated: 2026-01-05 - Fixed timestamp column conflict issue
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
    Main handler function for customer segmentation analysis.
    
    Args:
        event: Lambda event containing segmentation parameters
        handler_context: Handler context with AWS integration methods
        
    Returns:
        dict: Customer segments with behavioral metrics and classifications
    """
    
    # Log start of analysis
    handler_context.log('INFO', 'Starting customer segmentation analysis', event=event)
    
    # Extract parameters from event
    segmentation_method = event.get('method', 'rfm')  # RFM, CLV, or behavioral
    lookback_days = event.get('lookback_days', 365)
    min_transactions = event.get('min_transactions', 2)
    
    # Load sample dataset from S3
    df = handler_context.get_s3_data("raw/sample-dataset/")
    
    handler_context.log('INFO', f'Loaded {len(df)} transactions for segmentation analysis')
    
    # Filter to recent data based on lookback period (but ensure we have some data)
    # Use the max timestamp from the data as reference point to avoid timezone issues
    max_timestamp = df.select(pl.col("timestamp").max()).item()
    cutoff_date = max_timestamp - timedelta(days=lookback_days)
    df_filtered = df.filter(pl.col("timestamp") >= cutoff_date)
    
    # If no data in the lookback period, use all available data
    if len(df_filtered) == 0:
        handler_context.log('INFO', f'No data in {lookback_days} day lookback, using all available data')
        df_filtered = df
    else:
        df = df_filtered
    
    handler_context.log('INFO', f'After date filtering ({lookback_days} days): {len(df)} transactions')
    
    # Debug: Log some sample data
    if len(df) > 0:
        handler_context.log('INFO', f'Sample data columns: {df.columns}')
        handler_context.log('INFO', f'Sample data types: {df.dtypes}')
        handler_context.log('INFO', f'Date range: {df.select(pl.col("timestamp").min().alias("min_timestamp"), pl.col("timestamp").max().alias("max_timestamp")).to_dicts()[0]}')
        handler_context.log('INFO', f'Unique customers: {df.select(pl.col("customer_id").n_unique()).item()}')
    
    # Calculate customer-level metrics
    customer_metrics = df.group_by("customer_id").agg([
        # Recency: Days since last purchase (use max timestamp from data as reference)
        (pl.lit(max_timestamp) - pl.col("timestamp").max()).dt.total_days().alias("days_since_last_purchase"),
        
        # Frequency: Number of transactions
        pl.col("timestamp").count().alias("transaction_frequency"),
        
        # Monetary: Total and average spend
        pl.col("amount").sum().alias("total_spend"),
        pl.col("amount").mean().alias("avg_transaction_amount"),
        
        # Behavioral metrics
        pl.col("category").n_unique().alias("categories_purchased"),
        pl.col("region").mode().first().alias("primary_region"),
        pl.col("timestamp").min().alias("first_purchase_date"),
        pl.col("timestamp").max().alias("last_purchase_date"),
        
        # Product diversity
        pl.col("product_id").n_unique().alias("unique_products_purchased")
    ])
    
    # Filter customers with minimum transaction threshold (but be more lenient)
    customer_metrics = customer_metrics.filter(
        pl.col("transaction_frequency") >= min(min_transactions, 1)  # At least 1 transaction
    )
    
    handler_context.log('INFO', f'Analyzing {len(customer_metrics)} customers with {min(min_transactions, 1)}+ transactions')
    
    # Debug: Check if we have any customer metrics
    if len(customer_metrics) == 0:
        handler_context.log('ERROR', 'No customer metrics calculated - this indicates a data processing issue')
        # Return empty result with debug info
        return pl.DataFrame({
            "customer_segment": [],
            "segment_size": [],
            "segment_revenue": [],
            "avg_customer_value": [],
            "avg_frequency": [],
            "avg_recency": [],
            "avg_diversity": [],
            "revenue_share_pct": [],
            "customer_share_pct": [],
            "analysis_type": [],
            "analysis_timestamp": [],
            "segmentation_method": []
        })
    
    # Calculate additional derived metrics
    customer_metrics = customer_metrics.with_columns([
        # Customer tenure in days
        (pl.col("last_purchase_date") - pl.col("first_purchase_date")).dt.total_days().alias("customer_tenure_days"),
        
        # Purchase velocity (transactions per month)
        (pl.col("transaction_frequency") / 
         ((pl.col("last_purchase_date") - pl.col("first_purchase_date")).dt.total_days() / 30.44)).alias("monthly_purchase_rate"),
        
        # Category diversity score (0-1)
        (pl.col("categories_purchased") / 10.0).clip(0, 1).alias("category_diversity_score")
    ])
    
    # Handle edge cases for new customers
    customer_metrics = customer_metrics.with_columns([
        pl.when(pl.col("customer_tenure_days") <= 0)
        .then(pl.col("transaction_frequency"))
        .otherwise(pl.col("monthly_purchase_rate"))
        .alias("monthly_purchase_rate")
    ])
    
    # Perform segmentation based on selected method
    if segmentation_method == 'rfm':
        segmented_customers = perform_rfm_segmentation(customer_metrics, handler_context)
    elif segmentation_method == 'clv':
        segmented_customers = perform_clv_segmentation(customer_metrics, handler_context)
    else:  # behavioral
        segmented_customers = perform_behavioral_segmentation(customer_metrics, handler_context)
    
    # Add segment descriptions and recommendations
    segmented_customers = add_segment_insights(segmented_customers, handler_context)
    
    # Calculate segment summary statistics
    segment_summary = segmented_customers.group_by("customer_segment").agg([
        pl.col("customer_id").count().alias("segment_size"),
        pl.col("total_spend").sum().alias("segment_revenue"),
        pl.col("total_spend").mean().alias("avg_customer_value"),
        pl.col("transaction_frequency").mean().alias("avg_frequency"),
        pl.col("days_since_last_purchase").mean().alias("avg_recency"),
        pl.col("category_diversity_score").mean().alias("avg_diversity")
    ]).with_columns([
        (pl.col("segment_revenue") / pl.col("segment_revenue").sum() * 100).alias("revenue_share_pct"),
        (pl.col("segment_size") / pl.col("segment_size").sum() * 100).alias("customer_share_pct")
    ]).sort("segment_revenue", descending=True)
    
    # Add metadata columns to segment summary (not segmented_customers)
    segment_summary = segment_summary.with_columns([
        pl.lit("customer_segmentation").alias("analysis_type"),
        pl.lit(datetime.now().isoformat()).alias("analysis_ts"),
        pl.lit(segmentation_method).alias("segmentation_method")
    ])
    
    # Save detailed results to S3
    try:
        handler_context.save_results(segmented_customers, "customer-segmentation/customer_segments.parquet")
        handler_context.save_results(segment_summary, "customer-segmentation/segment_summary.parquet")
        handler_context.log('INFO', 'Customer segmentation results saved to S3')
    except Exception as e:
        handler_context.log('WARNING', f'Failed to save detailed results: {str(e)}')
    
    # Log summary statistics
    total_customers = len(segmented_customers)
    total_revenue = segmented_customers.select(pl.col("total_spend").sum()).item()
    segments_created = len(segment_summary)
    
    handler_context.log('INFO', 'Customer segmentation completed',
                       total_customers=total_customers,
                       total_revenue=total_revenue,
                       segments_created=segments_created,
                       segmentation_method=segmentation_method)
    
    # Return segment summary as main result (must be Polars DataFrame)
    return segment_summary


def perform_rfm_segmentation(customer_metrics, handler_context):
    """Perform RFM (Recency, Frequency, Monetary) segmentation."""
    
    handler_context.log('INFO', 'Performing RFM segmentation')
    
    # Check if we have enough customers for proper segmentation
    num_customers = len(customer_metrics)
    if num_customers < 5:
        handler_context.log('WARNING', f'Only {num_customers} customers available, using simple segmentation')
        # Simple segmentation for small datasets
        rfm_segmented = customer_metrics.with_columns([
            pl.when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.8))
            .then(pl.lit("Champions"))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.6))
            .then(pl.lit("Loyal Customers"))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.4))
            .then(pl.lit("Potential Loyalists"))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.2))
            .then(pl.lit("At Risk"))
            .otherwise(pl.lit("Lost Customers"))
            .alias("customer_segment")
        ])
        return rfm_segmented
    
    # Calculate RFM quintiles for larger datasets
    try:
        rfm_metrics = customer_metrics.with_columns([
            # Recency score (lower days = higher score)
            pl.col("days_since_last_purchase").qcut(5, labels=["5", "4", "3", "2", "1"]).alias("recency_score"),
            
            # Frequency score
            pl.col("transaction_frequency").qcut(5, labels=["1", "2", "3", "4", "5"]).alias("frequency_score"),
            
            # Monetary score
            pl.col("total_spend").qcut(5, labels=["1", "2", "3", "4", "5"]).alias("monetary_score")
        ])
    except Exception as e:
        handler_context.log('WARNING', f'Quintile calculation failed: {str(e)}, using percentile-based segmentation')
        # Fallback to percentile-based segmentation
        rfm_metrics = customer_metrics.with_columns([
            # Recency score (lower days = higher score)
            pl.when(pl.col("days_since_last_purchase") <= pl.col("days_since_last_purchase").quantile(0.2))
            .then(pl.lit(5))
            .when(pl.col("days_since_last_purchase") <= pl.col("days_since_last_purchase").quantile(0.4))
            .then(pl.lit(4))
            .when(pl.col("days_since_last_purchase") <= pl.col("days_since_last_purchase").quantile(0.6))
            .then(pl.lit(3))
            .when(pl.col("days_since_last_purchase") <= pl.col("days_since_last_purchase").quantile(0.8))
            .then(pl.lit(2))
            .otherwise(pl.lit(1))
            .alias("recency_score"),
            
            # Frequency score
            pl.when(pl.col("transaction_frequency") >= pl.col("transaction_frequency").quantile(0.8))
            .then(pl.lit(5))
            .when(pl.col("transaction_frequency") >= pl.col("transaction_frequency").quantile(0.6))
            .then(pl.lit(4))
            .when(pl.col("transaction_frequency") >= pl.col("transaction_frequency").quantile(0.4))
            .then(pl.lit(3))
            .when(pl.col("transaction_frequency") >= pl.col("transaction_frequency").quantile(0.2))
            .then(pl.lit(2))
            .otherwise(pl.lit(1))
            .alias("frequency_score"),
            
            # Monetary score
            pl.when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.8))
            .then(pl.lit(5))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.6))
            .then(pl.lit(4))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.4))
            .then(pl.lit(3))
            .when(pl.col("total_spend") >= pl.col("total_spend").quantile(0.2))
            .then(pl.lit(2))
            .otherwise(pl.lit(1))
            .alias("monetary_score")
        ])
    
    # Convert scores to numeric for calculation if they're not already
    # Check if we need to convert string scores to numeric
    sample_score = rfm_metrics.select(pl.col("recency_score")).head(1)
    if len(sample_score) > 0:
        first_score = sample_score.item()
        if isinstance(first_score, str):
            rfm_metrics = rfm_metrics.with_columns([
                pl.col("recency_score").cast(pl.Int32),
                pl.col("frequency_score").cast(pl.Int32),
                pl.col("monetary_score").cast(pl.Int32)
            ])
    
    # Calculate RFM score and assign segments
    rfm_segmented = rfm_metrics.with_columns([
        (pl.col("recency_score") + pl.col("frequency_score") + pl.col("monetary_score")).alias("rfm_score")
    ]).with_columns([
        pl.when(pl.col("rfm_score") >= 13)
        .then(pl.lit("Champions"))
        .when(pl.col("rfm_score") >= 11)
        .then(pl.lit("Loyal Customers"))
        .when(pl.col("rfm_score") >= 9)
        .then(pl.lit("Potential Loyalists"))
        .when(pl.col("rfm_score") >= 7)
        .then(pl.lit("At Risk"))
        .when(pl.col("rfm_score") >= 5)
        .then(pl.lit("Cannot Lose Them"))
        .otherwise(pl.lit("Lost Customers"))
        .alias("customer_segment")
    ])
    
    return rfm_segmented


def perform_clv_segmentation(customer_metrics, handler_context):
    """Perform Customer Lifetime Value based segmentation."""
    
    handler_context.log('INFO', 'Performing CLV segmentation')
    
    # Calculate predicted CLV using simplified formula
    # CLV = (Average Order Value) × (Purchase Frequency) × (Customer Lifespan)
    clv_metrics = customer_metrics.with_columns([
        # Estimate customer lifespan based on tenure and purchase rate
        pl.when(pl.col("monthly_purchase_rate") > 0)
        .then(pl.col("customer_tenure_days") / 30.44 + 12)  # Add 12 months projected
        .otherwise(pl.lit(12))
        .alias("estimated_lifespan_months"),
        
        # Monthly CLV
        (pl.col("avg_transaction_amount") * pl.col("monthly_purchase_rate")).alias("monthly_clv")
    ]).with_columns([
        # Total predicted CLV
        (pl.col("monthly_clv") * pl.col("estimated_lifespan_months")).alias("predicted_clv")
    ])
    
    # Segment based on CLV percentiles
    clv_segmented = clv_metrics.with_columns([
        pl.when(pl.col("predicted_clv") >= pl.col("predicted_clv").quantile(0.9))
        .then(pl.lit("High Value"))
        .when(pl.col("predicted_clv") >= pl.col("predicted_clv").quantile(0.7))
        .then(pl.lit("Medium-High Value"))
        .when(pl.col("predicted_clv") >= pl.col("predicted_clv").quantile(0.4))
        .then(pl.lit("Medium Value"))
        .when(pl.col("predicted_clv") >= pl.col("predicted_clv").quantile(0.2))
        .then(pl.lit("Low-Medium Value"))
        .otherwise(pl.lit("Low Value"))
        .alias("customer_segment")
    ])
    
    return clv_segmented


def perform_behavioral_segmentation(customer_metrics, handler_context):
    """Perform behavioral segmentation based on purchase patterns."""
    
    handler_context.log('INFO', 'Performing behavioral segmentation')
    
    # Create behavioral segments based on multiple dimensions
    behavioral_segmented = customer_metrics.with_columns([
        # Classify based on purchase behavior patterns
        pl.when(
            (pl.col("transaction_frequency") >= 10) & 
            (pl.col("category_diversity_score") >= 0.6)
        )
        .then(pl.lit("Power Shoppers"))
        .when(
            (pl.col("days_since_last_purchase") <= 30) & 
            (pl.col("monthly_purchase_rate") >= 2)
        )
        .then(pl.lit("Frequent Buyers"))
        .when(
            (pl.col("avg_transaction_amount") >= pl.col("avg_transaction_amount").quantile(0.8))
        )
        .then(pl.lit("Big Spenders"))
        .when(
            (pl.col("category_diversity_score") >= 0.7)
        )
        .then(pl.lit("Category Explorers"))
        .when(
            (pl.col("days_since_last_purchase") <= 60) & 
            (pl.col("transaction_frequency") >= 3)
        )
        .then(pl.lit("Regular Customers"))
        .when(
            (pl.col("days_since_last_purchase") > 180)
        )
        .then(pl.lit("Dormant Customers"))
        .otherwise(pl.lit("Occasional Buyers"))
        .alias("customer_segment")
    ])
    
    return behavioral_segmented


def add_segment_insights(segmented_customers, handler_context):
    """Add insights and recommendations for each segment."""
    
    # Define segment characteristics and recommendations
    segment_insights = {
        "Champions": {
            "description": "Best customers with high value, frequency, and recent purchases",
            "recommendation": "Reward with exclusive offers and early access to new products"
        },
        "Loyal Customers": {
            "description": "Consistent customers with good value and regular purchases",
            "recommendation": "Maintain engagement with loyalty programs and personalized offers"
        },
        "Potential Loyalists": {
            "description": "Recent customers with good potential for increased engagement",
            "recommendation": "Nurture with targeted campaigns and product recommendations"
        },
        "At Risk": {
            "description": "Previously good customers showing signs of decreased engagement",
            "recommendation": "Re-engage with special offers and win-back campaigns"
        },
        "Cannot Lose Them": {
            "description": "High-value customers who haven't purchased recently",
            "recommendation": "Immediate intervention with personalized outreach and incentives"
        },
        "Lost Customers": {
            "description": "Previously active customers who have stopped purchasing",
            "recommendation": "Aggressive win-back campaigns or survey for feedback"
        },
        "High Value": {
            "description": "Customers with highest predicted lifetime value",
            "recommendation": "VIP treatment with premium services and exclusive access"
        },
        "Medium-High Value": {
            "description": "Valuable customers with good growth potential",
            "recommendation": "Upsell and cross-sell opportunities with premium products"
        },
        "Medium Value": {
            "description": "Solid customers forming the core customer base",
            "recommendation": "Maintain satisfaction with regular engagement and offers"
        },
        "Low-Medium Value": {
            "description": "Customers with moderate value and potential for growth",
            "recommendation": "Encourage increased purchase frequency with targeted promotions"
        },
        "Low Value": {
            "description": "Customers with limited spending but potential for development",
            "recommendation": "Cost-effective marketing focused on increasing engagement"
        },
        "Power Shoppers": {
            "description": "High-frequency buyers across multiple categories",
            "recommendation": "Leverage as brand advocates and provide bulk purchase incentives"
        },
        "Frequent Buyers": {
            "description": "Customers who purchase regularly and recently",
            "recommendation": "Maintain momentum with subscription services and auto-replenishment"
        },
        "Big Spenders": {
            "description": "Customers who make large purchases",
            "recommendation": "Focus on high-margin products and premium service experiences"
        },
        "Category Explorers": {
            "description": "Customers who purchase across many product categories",
            "recommendation": "Cross-sell complementary products and new category introductions"
        },
        "Regular Customers": {
            "description": "Consistent customers with predictable purchase patterns",
            "recommendation": "Maintain satisfaction and gradually increase purchase frequency"
        },
        "Dormant Customers": {
            "description": "Previously active customers who haven't purchased recently",
            "recommendation": "Re-engagement campaigns with compelling offers and new product alerts"
        },
        "Occasional Buyers": {
            "description": "Infrequent customers with sporadic purchase patterns",
            "recommendation": "Increase purchase frequency with targeted promotions and reminders"
        }
    }
    
    # Add insights to the segmented customers
    insights_df = pl.DataFrame([
        {"customer_segment": segment, **insights} 
        for segment, insights in segment_insights.items()
    ])
    
    # Join insights with customer data
    result = segmented_customers.join(insights_df, on="customer_segment", how="left")
    
    return result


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
            for i in range(2000):
                customer_id = f'CUST_{random.randint(1, 200):06d}'  # Fewer customers for better segmentation
                data.append({
                    'timestamp': datetime.now() - timedelta(days=random.randint(0, 365)),
                    'customer_id': customer_id,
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
        'method': 'rfm',
        'lookback_days': 365,
        'min_transactions': 2
    }
    
    mock_context = MockContext()
    result = handler(test_event, mock_context)
    print("\nSegmentation Results:")
    print(result)