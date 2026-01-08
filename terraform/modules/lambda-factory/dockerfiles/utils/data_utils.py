"""
Data processing utilities for Lambda analytics functions.
"""

import polars as pl
from typing import List, Dict, Any, Optional
from datetime import datetime, date


def filter_by_date_range(df: pl.DataFrame, 
                        date_column: str, 
                        start_date: Optional[str] = None, 
                        end_date: Optional[str] = None) -> pl.DataFrame:
    """Filter DataFrame by date range."""
    if start_date:
        df = df.filter(pl.col(date_column) >= start_date)
    if end_date:
        df = df.filter(pl.col(date_column) <= end_date)
    return df


def aggregate_by_columns(df: pl.DataFrame, 
                        group_by: List[str], 
                        agg_columns: Dict[str, str]) -> pl.DataFrame:
    """Aggregate DataFrame by specified columns."""
    agg_exprs = []
    for col, agg_func in agg_columns.items():
        if agg_func == 'sum':
            agg_exprs.append(pl.col(col).sum().alias(f"{col}_sum"))
        elif agg_func == 'mean':
            agg_exprs.append(pl.col(col).mean().alias(f"{col}_mean"))
        elif agg_func == 'count':
            agg_exprs.append(pl.col(col).count().alias(f"{col}_count"))
        elif agg_func == 'max':
            agg_exprs.append(pl.col(col).max().alias(f"{col}_max"))
        elif agg_func == 'min':
            agg_exprs.append(pl.col(col).min().alias(f"{col}_min"))
    
    return df.group_by(group_by).agg(agg_exprs)


def add_time_features(df: pl.DataFrame, timestamp_column: str) -> pl.DataFrame:
    """Add time-based features to DataFrame."""
    return df.with_columns([
        pl.col(timestamp_column).dt.year().alias('year'),
        pl.col(timestamp_column).dt.month().alias('month'),
        pl.col(timestamp_column).dt.day().alias('day'),
        pl.col(timestamp_column).dt.weekday().alias('weekday'),
        pl.col(timestamp_column).dt.hour().alias('hour'),
        pl.col(timestamp_column).dt.quarter().alias('quarter')
    ])


def calculate_percentiles(df: pl.DataFrame, 
                         column: str, 
                         percentiles: List[float] = [0.25, 0.5, 0.75, 0.95]) -> Dict[str, float]:
    """Calculate percentiles for a numeric column."""
    result = {}
    for p in percentiles:
        result[f"p{int(p*100)}"] = df.select(pl.col(column).quantile(p)).item()
    return result


def detect_outliers(df: pl.DataFrame, column: str, method: str = 'iqr') -> pl.DataFrame:
    """Detect outliers in a numeric column."""
    if method == 'iqr':
        q1 = df.select(pl.col(column).quantile(0.25)).item()
        q3 = df.select(pl.col(column).quantile(0.75)).item()
        iqr = q3 - q1
        lower_bound = q1 - 1.5 * iqr
        upper_bound = q3 + 1.5 * iqr
        
        return df.with_columns([
            ((pl.col(column) < lower_bound) | (pl.col(column) > upper_bound)).alias(f"{column}_outlier")
        ])
    
    return df


def create_summary_stats(df: pl.DataFrame, numeric_columns: Optional[List[str]] = None) -> Dict[str, Any]:
    """Create summary statistics for DataFrame."""
    if numeric_columns is None:
        numeric_columns = [col for col, dtype in zip(df.columns, df.dtypes) 
                          if dtype in [pl.Int64, pl.Float64, pl.Int32, pl.Float32]]
    
    summary = {
        'total_rows': len(df),
        'total_columns': len(df.columns),
        'numeric_columns': len(numeric_columns),
        'column_stats': {}
    }
    
    for col in numeric_columns:
        stats = df.select([
            pl.col(col).count().alias('count'),
            pl.col(col).mean().alias('mean'),
            pl.col(col).std().alias('std'),
            pl.col(col).min().alias('min'),
            pl.col(col).max().alias('max'),
            pl.col(col).quantile(0.25).alias('q25'),
            pl.col(col).quantile(0.5).alias('median'),
            pl.col(col).quantile(0.75).alias('q75')
        ]).to_dicts()[0]
        
        summary['column_stats'][col] = stats
    
    return summary