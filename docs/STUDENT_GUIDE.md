# Student Guide: Creating Your Own Analytics Function

Welcome to the Data Lake Analytics Workshop! This guide will walk you through creating your own analytics function that runs in the cloud.

## Quick Start (5 minutes)

### Step 1: Fork the Repository
1. Go to the workshop repository on GitHub
2. Click "Fork" in the top right
3. Clone your fork: `git clone https://github.com/YOUR_USERNAME/data-lake-workshop.git`

### Step 2: Copy the Template
```bash
# For Python:
cp analytics/python/_template.py analytics/python/my_analysis.py

# For R:
cp analytics/r/_template.R analytics/r/my_analysis.R
```

### Step 3: Edit Your Analysis
Open your new file and edit the `analyze()` function. Here's a simple example:

**Python:**
```python
def analyze(df, params):
    # Count transactions by region
    result = df.group_by("region").agg([
        pl.col("amount").sum().alias("total_sales"),
        pl.col("amount").count().alias("num_transactions")
    ])
    return result
```

**R:**
```r
analyze <- function(df, params) {
  # Count transactions by region
  result <- df %>%
    group_by(region) %>%
    summarise(
      total_sales = sum(amount),
      num_transactions = n()
    )
  return(result)
}
```

### Step 4: Test Locally
```bash
# Python
python analytics/python/my_analysis.py

# R
Rscript -e "source('analytics/r/my_analysis.R'); test_analysis()"
```

### Step 5: Deploy
```bash
git add analytics/python/my_analysis.py
git commit -m "Add my analysis function"
git push origin main
```

Your function will be automatically deployed! Check the GitHub Actions tab for your function URL.

---

## Data Schema

Your `analyze()` function receives a DataFrame with transaction data:

| Column | Type | Description | Example Values |
|--------|------|-------------|----------------|
| `timestamp` | datetime | When the transaction occurred | 2024-03-15 14:30:00 |
| `customer_id` | string | Unique customer identifier | CUST_000123 |
| `product_id` | string | Unique product identifier | PROD_4567 |
| `amount` | float | Transaction amount in USD | 149.99 |
| `region` | string | Geographic region | us-east, us-west, us-central, us-south |
| `category` | string | Product category | Electronics, Clothing, Books, etc. |

**Available Categories:** Electronics, Clothing, Home & Garden, Books, Sports, Automotive, Health, Beauty, Toys, Food

---

## Using Parameters

You can pass parameters to your function via the API request. This lets you create flexible, reusable analyses.

### Python Example
```python
def analyze(df, params):
    # Get parameters with defaults
    region = params.get("region")  # None if not provided
    min_amount = params.get("min_amount", 0)  # Default to 0
    top_n = params.get("top_n", 10)  # Default to 10
    
    # Apply filters
    if region:
        df = df.filter(pl.col("region") == region)
    
    if min_amount > 0:
        df = df.filter(pl.col("amount") >= min_amount)
    
    # Your analysis...
    result = df.group_by("category").agg([
        pl.col("amount").sum().alias("total")
    ]).sort("total", descending=True).head(top_n)
    
    return result
```

### R Example
```r
analyze <- function(df, params) {
  # Get parameters with defaults
  region <- params$region  # NULL if not provided
  min_amount <- if (is.null(params$min_amount)) 0 else params$min_amount
  top_n <- if (is.null(params$top_n)) 10 else params$top_n
  
  # Apply filters
  if (!is.null(region)) {
    df <- df %>% filter(region == !!region)
  }
  
  if (min_amount > 0) {
    df <- df %>% filter(amount >= min_amount)
  }
  
  # Your analysis...
  result <- df %>%
    group_by(category) %>%
    summarise(total = sum(amount)) %>%
    arrange(desc(total)) %>%
    head(top_n)
  
  return(result)
}
```

### Calling Your Function with Parameters
```bash
curl -X POST "YOUR_FUNCTION_URL" \
  -H "Content-Type: application/json" \
  -d '{"region": "us-east", "min_amount": 100, "top_n": 5}'
```

---

## Common Analysis Patterns

### 1. Aggregation by Group
```python
# Python - Total sales by category
result = df.group_by("category").agg([
    pl.col("amount").sum().alias("total_sales"),
    pl.col("amount").mean().alias("avg_sale"),
    pl.col("amount").count().alias("num_sales")
]).sort("total_sales", descending=True)
```

```r
# R - Total sales by category
result <- df %>%
  group_by(category) %>%
  summarise(
    total_sales = sum(amount),
    avg_sale = mean(amount),
    num_sales = n()
  ) %>%
  arrange(desc(total_sales))
```

### 2. Filtering Data
```python
# Python - High-value transactions in specific region
result = df.filter(
    (pl.col("region") == "us-east") & 
    (pl.col("amount") > 200)
)
```

```r
# R - High-value transactions in specific region
result <- df %>%
  filter(region == "us-east", amount > 200)
```

### 3. Time-Based Analysis
```python
# Python - Sales by month
result = df.with_columns([
    pl.col("timestamp").dt.month().alias("month")
]).group_by("month").agg([
    pl.col("amount").sum().alias("monthly_sales")
]).sort("month")
```

```r
# R - Sales by month
library(lubridate)
result <- df %>%
  mutate(month = month(timestamp)) %>%
  group_by(month) %>%
  summarise(monthly_sales = sum(amount)) %>%
  arrange(month)
```

### 4. Customer Analysis
```python
# Python - Top customers by spend
result = df.group_by("customer_id").agg([
    pl.col("amount").sum().alias("total_spend"),
    pl.col("amount").count().alias("num_purchases")
]).sort("total_spend", descending=True).head(20)
```

```r
# R - Top customers by spend
result <- df %>%
  group_by(customer_id) %>%
  summarise(
    total_spend = sum(amount),
    num_purchases = n()
  ) %>%
  arrange(desc(total_spend)) %>%
  head(20)
```

### 5. Cross-Tabulation
```python
# Python - Sales by region and category
result = df.group_by(["region", "category"]).agg([
    pl.col("amount").sum().alias("sales")
]).pivot(
    values="sales",
    index="region",
    columns="category"
)
```

```r
# R - Sales by region and category
library(tidyr)
result <- df %>%
  group_by(region, category) %>%
  summarise(sales = sum(amount), .groups = "drop") %>%
  pivot_wider(names_from = category, values_from = sales)
```

---

## Troubleshooting

### "Module not found" Error
Make sure you're using the libraries available in the container:
- **Python:** polars, pandas, numpy, boto3
- **R:** dplyr, tidyr, lubridate, jsonlite

### "Function must return a DataFrame" Error
Your `analyze()` function must return a Polars DataFrame (Python) or data.frame (R), not a list or other type.

```python
# Wrong - returns a dict
def analyze(df, params):
    return {"total": df["amount"].sum()}

# Correct - returns a DataFrame
def analyze(df, params):
    return df.select(pl.col("amount").sum().alias("total"))
```

### Deployment Failed
1. Check the GitHub Actions tab for error messages
2. Make sure your file has no syntax errors (test locally first!)
3. Ensure your file is in the correct directory (`analytics/python/` or `analytics/r/`)

### Function Returns Empty Results
1. Check your filters - they might be too restrictive
2. Print debug info locally: `print(len(df))` after each filter
3. Try with no parameters first to see all data

### Timeout Errors
Your function has 30 seconds to complete. If processing large data:
1. Filter data early in your function
2. Use efficient operations (avoid loops)
3. Limit result size with `.head(n)`

---

## Testing Your Function

### Local Testing
Both templates include a test harness that generates sample data:

```bash
# Python
python analytics/python/my_analysis.py

# R
Rscript -e "source('analytics/r/my_analysis.R'); test_analysis()"
```

### Testing Deployed Function
After deployment, test with curl:

```bash
# No parameters
curl -X POST "YOUR_FUNCTION_URL" \
  -H "Content-Type: application/json" \
  -d '{}'

# With parameters
curl -X POST "YOUR_FUNCTION_URL" \
  -H "Content-Type: application/json" \
  -d '{"region": "us-west", "min_amount": 50}'
```

---

## Getting Help

1. **Check the examples:** Look at existing functions in `analytics/python/` and `analytics/r/`
2. **Read the error message:** GitHub Actions logs show detailed error information
3. **Test locally first:** Always test before pushing
4. **Ask your instructor:** They can help debug deployment issues

Good luck with your analysis! 🚀
