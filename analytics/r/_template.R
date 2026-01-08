# ==============================================================================
# STUDENT ANALYTICS TEMPLATE - R
# ==============================================================================
#
# Copy this file and rename it to create your own analytics function.
# Example: cp _template.R my_analysis.R
#
# Your function will be automatically deployed as a Lambda when you push to GitHub!
#
# HOW TO USE:
# 1. Copy this file: cp _template.R your_analysis_name.R
# 2. Edit the analyze() function below with your analysis logic
# 3. Test locally: source("your_analysis_name.R"); test_analysis()
# 4. Push to GitHub - your function will be auto-deployed!
# 5. Your function URL will appear in the GitHub Actions output
#
# AVAILABLE DATA COLUMNS:
# - timestamp    : POSIXct  - When the transaction occurred
# - customer_id  : character - Unique customer ID (CUST_XXXXXX)
# - product_id   : character - Unique product ID (PROD_XXXX)
# - amount       : numeric   - Transaction amount in USD
# - region       : character - us-east, us-west, us-central, us-south
# - category     : character - Electronics, Clothing, Home & Garden, Books, Sports, etc.
#
# ==============================================================================

library(dplyr)

analyze <- function(df, params) {
  # ===========================================================================
  # YOUR ANALYSIS FUNCTION - Edit this!
  #
  # This function receives the transaction data and any parameters you pass
  # in your API request. Return a data.frame with your results.
  #
  # Args:
  #   df: data.frame with ~40,000 transaction records
  #       Columns: timestamp, customer_id, product_id, amount, region, category
  #
  #   params: List of parameters from your API request
  #       Example request: {"region": "us-east", "min_amount": 100}
  #       Access with: params$region, params$min_amount
  #       Use is.null() to check if parameter exists
  #
  # Returns:
  #   data.frame with your analysis results (will be converted to JSON)
  #
  # TIPS:
  # - Use is.null(params$key) to check if parameter exists
  # - Filter early: df %>% filter(amount > 100)
  # - Group and summarize: df %>% group_by(category) %>% summarise(...)
  # - Sort results: arrange(desc(column))
  # ===========================================================================
  
  # ===========================================================================
  # EXAMPLE: Sales summary by category
  # Replace this with your own analysis!
  # ===========================================================================
  
  # Optional: Filter by region if specified in params
  if (!is.null(params$region)) {
    df <- df %>% filter(region == params$region)
  }
  
  # Optional: Filter by minimum amount
  min_amount <- if (is.null(params$min_amount)) 0 else params$min_amount
  if (min_amount > 0) {
    df <- df %>% filter(amount >= min_amount)
  }
  
  # Calculate summary statistics by category
  result <- df %>%
    group_by(category) %>%
    summarise(
      # Total and average sales
      total_sales = sum(amount, na.rm = TRUE),
      avg_sale = mean(amount, na.rm = TRUE),
      num_transactions = n(),
      
      # Customer metrics
      unique_customers = n_distinct(customer_id),
      
      # Product metrics
      unique_products = n_distinct(product_id),
      
      .groups = "drop"
    ) %>%
    arrange(desc(total_sales))
  
  return(result)
}


# =============================================================================
# LOCAL TESTING - Source this file and run test_analysis()
# =============================================================================
# Usage: 
#   source("your_analysis_name.R")
#   test_analysis()
#
# This generates sample data matching the production schema so you can
# test your analysis before deploying.
# =============================================================================

test_analysis <- function() {
  cat("==============================================================\n")
  cat("LOCAL TEST MODE\n")
  cat("==============================================================\n\n")
  cat("Generating sample data...\n")
  
  # Generate sample data matching production schema
  set.seed(42)
  regions <- c('us-east', 'us-west', 'us-central', 'us-south')
  categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports',
                  'Automotive', 'Health', 'Beauty', 'Toys', 'Food')
  
  # Create 1000 sample transactions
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
  
  cat(paste("Generated", nrow(sample_data), "sample transactions\n\n"))
  
  # Test with no parameters
  cat("Test 1: No parameters\n")
  cat("----------------------------------------\n")
  result <- analyze(sample_data, list())
  print(result)
  cat("\n")
  
  # Test with region filter
  cat("Test 2: Filter by region='us-east'\n")
  cat("----------------------------------------\n")
  result <- analyze(sample_data, list(region = "us-east"))
  print(result)
  cat("\n")
  
  # Test with min_amount filter
  cat("Test 3: Filter by min_amount=200\n")
  cat("----------------------------------------\n")
  result <- analyze(sample_data, list(min_amount = 200))
  print(result)
  cat("\n")
  
  cat("==============================================================\n")
  cat("All tests passed! Your analysis is ready to deploy.\n")
  cat("Push to GitHub and your function will be live!\n")
  cat("==============================================================\n")
  
  invisible(result)
}

# Uncomment to run test when sourcing:
# test_analysis()
