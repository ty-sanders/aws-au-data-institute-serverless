# Design Document: Student Analytics Templates

## Overview

This design creates a simplified template system that allows college students to add their own analytics queries to the Data Lake Analytics Workshop with minimal boilerplate. Students write only an `analyze(df, params)` function, while the framework handles all AWS Lambda integration, S3 data loading, error handling, and deployment automation.

The key innovation is a "convention over configuration" approach where:
1. Students drop a file in `analytics/python/` or `analytics/r/`
2. The Lambda Factory auto-discovers and deploys it
3. GitHub Actions handles CI/CD on push to main

## Architecture

```mermaid
graph TB
    subgraph "Student Workflow"
        A[Student writes analyze.py] --> B[Push to GitHub]
        B --> C[GitHub Action triggers]
    end
    
    subgraph "CI/CD Pipeline"
        C --> D[Validate syntax]
        D --> E[Build Docker image]
        E --> F[Push to ECR]
        F --> G[Deploy Lambda]
    end
    
    subgraph "Runtime"
        H[API Request] --> I[Lambda Handler]
        I --> J[Load S3 Data]
        J --> K[Call student's analyze fn]
        K --> L[Format & Return JSON]
    end
    
    G --> H
```

## Components and Interfaces

### 1. Python Template (`analytics/python/_template.py`)

The template provides a minimal structure students copy and modify:

```python
"""
[Your Analysis Name] - Student Analytics Function

Description: [What does your analysis do?]
Author: [Your Name]
Date: [Date Created]
"""

import polars as pl

def analyze(df: pl.DataFrame, params: dict) -> pl.DataFrame:
    """
    Your analysis logic goes here.
    
    Args:
        df: Polars DataFrame with transaction data
            Columns: timestamp, customer_id, product_id, amount, region, category
        params: Dictionary of parameters from the API request
            Example: {"region": "us-east", "min_amount": 100}
    
    Returns:
        Polars DataFrame with your analysis results
    """
    # Example: Filter by region if specified
    if params.get("region"):
        df = df.filter(pl.col("region") == params["region"])
    
    # YOUR ANALYSIS CODE HERE
    # Example: Calculate total sales by category
    result = df.group_by("category").agg([
        pl.col("amount").sum().alias("total_sales"),
        pl.col("amount").count().alias("transaction_count"),
        pl.col("customer_id").n_unique().alias("unique_customers")
    ]).sort("total_sales", descending=True)
    
    return result


# ============================================================
# LOCAL TESTING - Run this file directly to test your analysis
# ============================================================
if __name__ == "__main__":
    from datetime import datetime, timedelta
    import random
    
    # Generate sample data matching production schema
    regions = ['us-east', 'us-west', 'us-central', 'us-south']
    categories = ['Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports']
    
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
    
    # Test your analysis
    params = {}  # Add test parameters here
    result = analyze(df, params)
    
    print("Analysis Results:")
    print(result)
```

### 2. R Template (`analytics/r/_template.R`)

```r
# [Your Analysis Name] - Student Analytics Function
#
# Description: [What does your analysis do?]
# Author: [Your Name]
# Date: [Date Created]

library(dplyr)

analyze <- function(df, params) {
  # Your analysis logic goes here.
  #
  # Args:
  #   df: data.frame with transaction data
  #       Columns: timestamp, customer_id, product_id, amount, region, category
  #   params: List of parameters from the API request
  #       Example: list(region = "us-east", min_amount = 100)
  #
  # Returns:
  #   data.frame with your analysis results
  
  # Example: Filter by region if specified
  if (!is.null(params$region)) {
    df <- df %>% filter(region == params$region)
  }
  
  # YOUR ANALYSIS CODE HERE
  # Example: Calculate total sales by category
  result <- df %>%
    group_by(category) %>%
    summarise(
      total_sales = sum(amount, na.rm = TRUE),
      transaction_count = n(),
      unique_customers = n_distinct(customer_id),
      .groups = "drop"
    ) %>%
    arrange(desc(total_sales))
  
  return(result)
}


# ============================================================
# LOCAL TESTING - Source this file and run test_analysis()
# ============================================================
test_analysis <- function() {
  # Generate sample data matching production schema
  set.seed(42)
  regions <- c('us-east', 'us-west', 'us-central', 'us-south')
  categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports')
  
  n_records <- 1000
  sample_data <- data.frame(
    timestamp = as.POSIXct("2024-01-01") + runif(n_records) * 365 * 24 * 60 * 60,
    customer_id = paste0('CUST_', sprintf('%06d', sample(1:200, n_records, replace = TRUE))),
    product_id = paste0('PROD_', sample(1000:9999, n_records, replace = TRUE)),
    amount = round(runif(n_records, 10, 500), 2),
    region = sample(regions, n_records, replace = TRUE),
    category = sample(categories, n_records, replace = TRUE),
    stringsAsFactors = FALSE
  )
  
  # Test your analysis
  params <- list()  # Add test parameters here
  result <- analyze(sample_data, params)
  
  cat("Analysis Results:\n")
  print(result)
  
  return(result)
}

# Uncomment to run test:
# test_analysis()
```

### 3. Updated Handler Framework

The handler framework needs to be updated to call the simplified `analyze()` function:

**Python Handler Update** (`handler.python.py`):

```python
def execute_analytics(self, event: Dict[str, Any]) -> Dict[str, Any]:
    """Execute the analytics function."""
    start_time = time.time()
    
    try:
        # Load data from S3
        df = self.get_s3_data("raw/sample-dataset/")
        
        # Extract parameters from event body
        params = {}
        if 'body' in event:
            try:
                params = json.loads(event['body']) if isinstance(event['body'], str) else event['body']
            except:
                params = event
        else:
            params = event
        
        # Check for new-style analyze() function first, fall back to handler()
        if hasattr(analytics_script, 'analyze'):
            result = analytics_script.analyze(df, params)
        elif hasattr(analytics_script, 'handler'):
            result = analytics_script.handler(event, self)
        else:
            raise AttributeError("Script must define 'analyze(df, params)' or 'handler(event, context)'")
        
        # ... rest of response formatting
```

### 4. GitHub Actions Workflow Update

The workflow needs to output function URLs after deployment:

```yaml
- name: Output Function URLs
  if: success()
  run: |
    cd terraform
    echo "## Deployed Function URLs" >> $GITHUB_STEP_SUMMARY
    echo "" >> $GITHUB_STEP_SUMMARY
    terraform output -json lambda_function_urls | jq -r 'to_entries[] | "- **\(.key)**: \(.value)"' >> $GITHUB_STEP_SUMMARY
```

## Data Models

### Sample Dataset Schema

Students work with a transaction dataset containing:

| Column | Type | Description |
|--------|------|-------------|
| `timestamp` | datetime | Transaction timestamp |
| `customer_id` | string | Unique customer identifier (CUST_XXXXXX) |
| `product_id` | string | Unique product identifier (PROD_XXXX) |
| `amount` | float | Transaction amount in USD |
| `region` | string | Geographic region (us-east, us-west, us-central, us-south) |
| `category` | string | Product category (Electronics, Clothing, Home & Garden, Books, Sports, etc.) |

### API Request/Response Format

**Request:**
```json
{
  "region": "us-east",
  "min_amount": 100,
  "category": "Electronics"
}
```

**Response:**
```json
{
  "metadata": {
    "rows": 10,
    "columns": ["category", "total_sales", "transaction_count"],
    "execution_time_ms": 245.5,
    "function_name": "dlw-workshop-python-my-analysis",
    "timestamp": "2026-01-08T10:30:00Z"
  },
  "results": [
    {"category": "Electronics", "total_sales": 125000.50, "transaction_count": 450},
    ...
  ]
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system—essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Template Function Signature Compatibility

*For any* valid student script that defines an `analyze(df, params)` function, THE Handler_Framework SHALL successfully invoke it and receive a DataFrame result.

**Validates: Requirements 1.1, 2.1**

### Property 2: Auto-Discovery Completeness

*For any* `.py` file added to `analytics/python/` or `.R` file added to `analytics/r/`, THE Lambda_Factory SHALL create a corresponding Lambda function with a predictable name pattern.

**Validates: Requirements 3.1, 3.2**

### Property 3: Parameter Pass-Through

*For any* JSON parameters sent in the API request body, THE Handler_Framework SHALL pass them to the student's `analyze()` function as the `params` argument without modification.

**Validates: Requirements 5.1, 5.2**

### Property 4: DataFrame Return Formatting

*For any* DataFrame returned by a student's `analyze()` function, THE Handler_Framework SHALL convert it to a JSON response containing both `metadata` and `results` fields.

**Validates: Requirements 1.5, 2.5**

### Property 5: Local Testing Equivalence

*For any* student script, running it locally with the template's test harness SHALL produce equivalent results to invoking the deployed Lambda function with the same parameters.

**Validates: Requirements 6.1, 6.2, 6.4**

## Error Handling

### Syntax Errors
- GitHub Actions validates syntax before deployment
- Clear error messages in workflow logs pointing to the problematic line

### Runtime Errors
- Handler catches exceptions and returns structured error response
- Error includes: type, message, timestamp, function name
- CloudWatch logs contain full stack trace

### Missing Dependencies
- Dockerfile includes common data science packages
- Students can request additional packages via PR to requirements file

### Invalid Return Types
- Handler validates that `analyze()` returns a DataFrame
- Clear error message if wrong type returned

## Testing Strategy

### Unit Tests
- Test template parsing and function discovery
- Test parameter extraction from various event formats
- Test DataFrame to JSON conversion

### Property-Based Tests
- **Property 1**: Generate random valid Python/R scripts with `analyze()` functions, verify handler invokes them
- **Property 3**: Generate random JSON parameter objects, verify they arrive unchanged in `analyze()`
- **Property 4**: Generate random DataFrames, verify JSON output structure

### Integration Tests
- Deploy test function, invoke via URL, verify response
- Test error handling with intentionally broken scripts

## File Structure

```
analytics/
├── python/
│   ├── _template.py              # Student template (copy this)
│   ├── customer_segmentation.py  # Example: existing function
│   ├── sales_analysis.py         # Example: existing function
│   └── my_analysis.py            # Student's new function
├── r/
│   ├── _template.R               # Student template (copy this)
│   ├── product_performance.R     # Example: existing function
│   ├── time_series_forecast.R    # Example: existing function
│   └── my_r_analysis.R           # Student's new function
└── README.md                     # Student documentation

docs/
└── STUDENT_GUIDE.md              # Detailed how-to guide
```
