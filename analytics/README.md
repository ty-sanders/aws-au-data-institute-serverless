# Analytics Functions

This directory contains analytics functions that are automatically deployed as AWS Lambda functions.

## 🚀 Quick Start for Students

**Want to create your own analytics function?** It's easy!

1. **Copy the template:**
   ```bash
   # Python
   cp python/_template.py python/my_analysis.py
   
   # R
   cp r/_template.R r/my_analysis.R
   ```

2. **Edit the `analyze()` function** with your analysis logic

3. **Test locally:**
   ```bash
   python python/my_analysis.py
   ```

4. **Push to GitHub** - your function deploys automatically!

📖 **Full Guide:** [docs/STUDENT_GUIDE.md](../docs/STUDENT_GUIDE.md)

---

## Directory Structure

```
analytics/
├── python/
│   ├── _template.py           # 📋 Copy this to start (Python)
│   ├── customer_segmentation.py
│   ├── sales_analysis.py
│   └── category_summary.py    # Simple example
├── r/
│   ├── _template.R            # 📋 Copy this to start (R)
│   ├── product_performance.R
│   ├── time_series_forecast.R
│   └── regional_summary.R     # Simple example
└── README.md
```

## Templates

| Template | Language | Description |
|----------|----------|-------------|
| `python/_template.py` | Python | Polars-based template with local testing |
| `r/_template.R` | R | dplyr-based template with local testing |

## How It Works

1. **You write:** Just the `analyze(df, params)` function
2. **We handle:** S3 data loading, error handling, JSON formatting, deployment
3. **Result:** Your function gets a URL you can call with any parameters

### Function Signature

```python
# Python
def analyze(df: pl.DataFrame, params: dict) -> pl.DataFrame:
    # df = transaction data (~40k rows)
    # params = your API request parameters
    # return = your analysis results
```

```r
# R
analyze <- function(df, params) {
  # df = transaction data (~40k rows)
  # params = your API request parameters
  # return = your analysis results
}
```

## Available Data

Your function receives transaction data with these columns:

| Column | Type | Description |
|--------|------|-------------|
| timestamp | datetime | Transaction time |
| customer_id | string | Customer ID (CUST_XXXXXX) |
| product_id | string | Product ID (PROD_XXXX) |
| amount | float | Amount in USD |
| region | string | us-east, us-west, us-central, us-south |
| category | string | Electronics, Clothing, Books, etc. |

## Naming Convention

- Files starting with `_` (like `_template.py`) are **not deployed**
- All other `.py` and `.R` files are automatically deployed
- Function name = `dlw-workshop-{language}-{filename}`
  - Example: `my_analysis.py` → `dlw-workshop-python-my-analysis`
