#!/usr/bin/env python3
"""
Generate synthetic e-commerce dataset for the Data Lake Analytics Workshop.

This script creates realistic transaction data with geographic and temporal partitioning
suitable for demonstrating data lake analytics with R and Python.
"""

import pandas as pd
import numpy as np
from datetime import datetime, timedelta
import os
import argparse
from pathlib import Path
import random


class SyntheticDataGenerator:
    """Generate synthetic e-commerce transaction data."""
    
    def __init__(self, seed=42):
        """Initialize the generator with a random seed for reproducibility."""
        np.random.seed(seed)
        random.seed(seed)
        
        # Define realistic data parameters
        self.regions = ['us-east', 'us-west', 'us-central', 'us-south']
        self.categories = [
            'Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports',
            'Beauty', 'Automotive', 'Toys', 'Food', 'Health'
        ]
        
        # Product ID ranges by category (for realistic distribution)
        self.product_ranges = {
            'Electronics': (1000, 1999),
            'Clothing': (2000, 2999),
            'Home & Garden': (3000, 3999),
            'Books': (4000, 4999),
            'Sports': (5000, 5999),
            'Beauty': (6000, 6999),
            'Automotive': (7000, 7999),
            'Toys': (8000, 8999),
            'Food': (9000, 9999),
            'Health': (10000, 10999)
        }
        
        # Regional preferences (some products sell better in certain regions)
        self.regional_preferences = {
            'us-east': {'Electronics': 1.3, 'Books': 1.2, 'Beauty': 1.1},
            'us-west': {'Electronics': 1.4, 'Sports': 1.2, 'Health': 1.3},
            'us-central': {'Automotive': 1.3, 'Home & Garden': 1.2, 'Food': 1.1},
            'us-south': {'Clothing': 1.2, 'Sports': 1.1, 'Food': 1.2}
        }
    
    def generate_customer_ids(self, num_customers=10000):
        """Generate realistic customer IDs."""
        return [f"CUST_{i:06d}" for i in range(1, num_customers + 1)]
    
    def generate_product_id(self, category):
        """Generate a product ID within the category range."""
        min_id, max_id = self.product_ranges[category]
        return f"PROD_{np.random.randint(min_id, max_id + 1)}"
    
    def generate_amount(self, category):
        """Generate realistic transaction amounts based on category."""
        # Different price ranges by category
        price_ranges = {
            'Electronics': (50, 2000),
            'Clothing': (20, 300),
            'Home & Garden': (15, 500),
            'Books': (10, 50),
            'Sports': (25, 400),
            'Beauty': (15, 150),
            'Automotive': (30, 800),
            'Toys': (10, 100),
            'Food': (5, 80),
            'Health': (20, 200)
        }
        
        min_price, max_price = price_ranges[category]
        # Use log-normal distribution for more realistic price distribution
        mean_log = np.log((min_price + max_price) / 2)
        std_log = 0.5
        amount = np.random.lognormal(mean_log, std_log)
        
        # Clamp to reasonable range
        return round(max(min_price, min(max_price, amount)), 2)
    
    def apply_regional_bias(self, category, region):
        """Apply regional preference bias to category selection."""
        bias = self.regional_preferences.get(region, {}).get(category, 1.0)
        return np.random.random() < (0.1 * bias)  # Base 10% chance, modified by bias
    
    def generate_transactions(self, num_transactions, year, region, customer_ids):
        """Generate transactions for a specific year and region."""
        transactions = []
        
        # Generate timestamps throughout the year
        start_date = datetime(year, 1, 1)
        end_date = datetime(year, 12, 31, 23, 59, 59)
        
        for _ in range(num_transactions):
            # Random timestamp within the year
            random_seconds = np.random.randint(0, int((end_date - start_date).total_seconds()))
            timestamp = start_date + timedelta(seconds=random_seconds)
            
            # Select category with regional bias
            category_weights = []
            for category in self.categories:
                base_weight = 1.0
                regional_multiplier = self.regional_preferences.get(region, {}).get(category, 1.0)
                category_weights.append(base_weight * regional_multiplier)
            
            # Normalize weights
            total_weight = sum(category_weights)
            category_probs = [w / total_weight for w in category_weights]
            category = np.random.choice(self.categories, p=category_probs)
            
            # Generate other fields
            customer_id = np.random.choice(customer_ids)
            product_id = self.generate_product_id(category)
            amount = self.generate_amount(category)
            
            transactions.append({
                'timestamp': timestamp,
                'customer_id': customer_id,
                'product_id': product_id,
                'amount': amount,
                'region': region,
                'category': category
            })
        
        return transactions
    
    def generate_dataset(self, output_dir, transactions_per_partition=5000):
        """Generate the complete dataset with partitioning."""
        output_path = Path(output_dir)
        output_path.mkdir(parents=True, exist_ok=True)
        
        # Generate customer IDs (shared across all partitions)
        customer_ids = self.generate_customer_ids()
        
        # Generate data for each year and region combination
        years = [2023, 2024]
        total_files = 0
        
        print(f"Generating synthetic e-commerce dataset...")
        print(f"Output directory: {output_path.absolute()}")
        print(f"Transactions per partition: {transactions_per_partition}")
        print(f"Years: {years}")
        print(f"Regions: {self.regions}")
        print()
        
        for year in years:
            for region in self.regions:
                print(f"Generating data for year={year}, region={region}...")
                
                # Generate transactions for this partition
                transactions = self.generate_transactions(
                    transactions_per_partition, year, region, customer_ids
                )
                
                # Convert to DataFrame
                df = pd.DataFrame(transactions)
                
                # Create partition directory
                partition_dir = output_path / f"year={year}" / f"region={region}"
                partition_dir.mkdir(parents=True, exist_ok=True)
                
                # Save as parquet file
                output_file = partition_dir / "data.parquet"
                df.to_parquet(output_file, index=False, compression='snappy')
                
                total_files += 1
                print(f"  Created: {output_file}")
                print(f"  Records: {len(df)}")
                print(f"  File size: {output_file.stat().st_size / 1024:.1f} KB")
                print()
        
        print(f"Dataset generation complete!")
        print(f"Total partitions: {total_files}")
        print(f"Total records: {total_files * transactions_per_partition}")
        
        # Generate summary statistics
        self.generate_summary_stats(output_path)
    
    def generate_summary_stats(self, output_path):
        """Generate summary statistics for the dataset."""
        print("Generating dataset summary...")
        
        # Read all parquet files and combine for summary
        all_data = []
        for year_dir in output_path.glob("year=*"):
            for region_dir in year_dir.glob("region=*"):
                parquet_file = region_dir / "data.parquet"
                if parquet_file.exists():
                    df = pd.read_parquet(parquet_file)
                    all_data.append(df)
        
        if all_data:
            combined_df = pd.concat(all_data, ignore_index=True)
            
            # Generate summary statistics
            summary = {
                'total_records': len(combined_df),
                'date_range': {
                    'start': combined_df['timestamp'].min().isoformat(),
                    'end': combined_df['timestamp'].max().isoformat()
                },
                'regions': sorted(combined_df['region'].unique().tolist()),
                'categories': sorted(combined_df['category'].unique().tolist()),
                'unique_customers': combined_df['customer_id'].nunique(),
                'unique_products': combined_df['product_id'].nunique(),
                'total_revenue': float(combined_df['amount'].sum()),
                'avg_transaction_amount': float(combined_df['amount'].mean()),
                'records_by_region': combined_df['region'].value_counts().to_dict(),
                'records_by_category': combined_df['category'].value_counts().to_dict(),
                'records_by_year': combined_df['timestamp'].dt.year.value_counts().to_dict()
            }
            
            # Save summary as JSON
            import json
            summary_file = output_path / "dataset_summary.json"
            with open(summary_file, 'w') as f:
                json.dump(summary, f, indent=2, default=str)
            
            print(f"Summary saved to: {summary_file}")
            print(f"Total records: {summary['total_records']:,}")
            print(f"Total revenue: ${summary['total_revenue']:,.2f}")
            print(f"Unique customers: {summary['unique_customers']:,}")
            print(f"Unique products: {summary['unique_products']:,}")


def main():
    """Main function to run the data generator."""
    parser = argparse.ArgumentParser(description='Generate synthetic e-commerce dataset')
    parser.add_argument(
        '--output-dir', 
        default='data/sample-dataset',
        help='Output directory for generated data (default: data/sample-dataset)'
    )
    parser.add_argument(
        '--transactions-per-partition',
        type=int,
        default=5000,
        help='Number of transactions per partition (default: 5000)'
    )
    parser.add_argument(
        '--seed',
        type=int,
        default=42,
        help='Random seed for reproducibility (default: 42)'
    )
    
    args = parser.parse_args()
    
    # Create generator and generate dataset
    generator = SyntheticDataGenerator(seed=args.seed)
    generator.generate_dataset(
        output_dir=args.output_dir,
        transactions_per_partition=args.transactions_per_partition
    )


if __name__ == '__main__':
    main()