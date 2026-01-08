# Regional and Product Summary - Student Example
#
# This example shows how to use the analyze() function to group by
# multiple columns (region and product_id).
#
# Author: Workshop Example

library(dplyr)

analyze <- function(df, params) {
  # Calculate summary statistics by region and product.
  #
  # Parameters:
  #   category (optional): Filter to specific category
  #   min_amount (optional): Minimum transaction amount
  #   top_n (optional): Limit to top N results by revenue
  
  # Filter by category if specified
  if (!is.null(params$category)) {
    df <- df %>% filter(category == params$category)
  }
  
  # Filter by minimum amount if specified
  min_amount <- if (is.null(params$min_amount)) 0 else params$min_amount
  if (min_amount > 0) {
    df <- df %>% filter(amount >= min_amount)
  }
  
  # Calculate regional and product statistics
  result <- df %>%
    group_by(region, product_id) %>%
    summarise(
      total_revenue = sum(amount, na.rm = TRUE),
      avg_transaction = mean(amount, na.rm = TRUE),
      num_transactions = n(),
      unique_customers = n_distinct(customer_id),
      .groups = "drop"
    ) %>%
    arrange(desc(total_revenue))
  
  # Limit to top N if specified
  if (!is.null(params$top_n)) {
    result <- head(result, as.integer(params$top_n))
  }
  
  return(result)
}


# Local testing
test_analysis <- function() {
  cat("Testing Regional and Product Summary...\n\n")
  
  # Generate sample data
  set.seed(42)
  regions <- c('us-east', 'us-west', 'us-central', 'us-south')
  categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports')
  
  n_records <- 1000
  df <- data.frame(
    timestamp = as.POSIXct("2024-01-01") + runif(n_records) * 365 * 24 * 60 * 60,
    customer_id = paste0('CUST_', sprintf('%06d', sample(1:200, n_records, replace = TRUE))),
    product_id = paste0('PROD_', sample(1000:9999, n_records, replace = TRUE)),
    amount = round(runif(n_records, 10, 500), 2),
    region = sample(regions, n_records, replace = TRUE),
    category = sample(categories, n_records, replace = TRUE),
    stringsAsFactors = FALSE
  )
  
  # Test 1: All regions and products (top 10)
  cat("Top 10 region/product combinations:\n")
  print(analyze(df, list(top_n = 10)))
  cat("\n")
  
  # Test 2: Electronics only
  cat("Electronics only (top 5):\n")
  print(analyze(df, list(category = "Electronics", top_n = 5)))
  cat("\n")
  
  # Test 3: High-value transactions
  cat("Transactions >= $200 (top 5):\n")
  print(analyze(df, list(min_amount = 200, top_n = 5)))
}

# Uncomment to run test:
# test_analysis()
