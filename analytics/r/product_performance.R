# Product Performance Analysis Function
#
# Analyzes product performance metrics across categories and regions,
# providing insights into market share, seasonal trends, and profitability.

library(dplyr)
library(lubridate)
library(jsonlite)

# Source utility functions
tryCatch({
  source("/var/task/utils/data_utils.R")
}, error = function(e) {
  # For local testing, define minimal utility functions
  format_large_number <- function(value) {
    if (abs(value) >= 1e9) {
      return(paste0(round(value / 1e9, 1), "B"))
    } else if (abs(value) >= 1e6) {
      return(paste0(round(value / 1e6, 1), "M"))
    } else if (abs(value) >= 1e3) {
      return(paste0(round(value / 1e3, 1), "K"))
    } else {
      return(as.character(round(value, 0)))
    }
  }
  
  format_currency <- function(value, currency = "USD") {
    if (currency == "USD") {
      return(paste0("$", format(value, big.mark = ",", nsmall = 2)))
    } else {
      return(paste0(format(value, big.mark = ",", nsmall = 2), " ", currency))
    }
  }
})

handler <- function(event, context) {
  # Log start of analysis
  context$log_message("INFO", "Starting product performance analysis", event = event)
  
  # Extract parameters from event
  analysis_period <- if (is.null(event$analysis_period)) "all" else event$analysis_period  # all, quarterly, monthly
  top_n_products <- if (is.null(event$top_n_products)) 20 else event$top_n_products
  category_filter <- if (is.null(event$category_filter)) c() else event$category_filter  # Empty means all categories
  
  # Load sample dataset from S3
  df <- context$get_s3_data("raw/sample-dataset/")
  
  context$log_message("INFO", paste("Loaded", nrow(df), "transactions for product analysis"))
  
  # Apply category filter if specified
  if (length(category_filter) > 0) {
    df <- df %>% filter(category %in% category_filter)
    context$log_message("INFO", paste("After category filtering:", nrow(df), "transactions"))
  }
  
  # Add time-based features for analysis
  df <- df %>%
    mutate(
      year = year(timestamp),
      month = month(timestamp),
      quarter = quarter(timestamp),
      weekday = wday(timestamp, label = TRUE),
      day_of_year = yday(timestamp)
    )
  
  # Perform comprehensive product performance analysis
  
  # 1. Overall product performance metrics
  product_metrics <- df %>%
    group_by(product_id, category) %>%
    summarise(
      total_revenue = sum(amount, na.rm = TRUE),
      total_sales = n(),
      avg_sale_amount = mean(amount, na.rm = TRUE),
      unique_customers = n_distinct(customer_id),
      regions_sold = n_distinct(region),
      first_sale_date = min(timestamp, na.rm = TRUE),
      last_sale_date = max(timestamp, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      days_on_market = as.numeric(difftime(last_sale_date, first_sale_date, units = "days")) + 1,
      daily_avg_revenue = total_revenue / pmax(days_on_market, 1),
      customer_penetration = unique_customers / total_sales,
      geographic_reach = regions_sold / 4  # Assuming 4 total regions
    )
  
  # 2. Category performance comparison
  category_performance <- df %>%
    group_by(category) %>%
    summarise(
      category_revenue = sum(amount, na.rm = TRUE),
      category_sales = n(),
      unique_products = n_distinct(product_id),
      unique_customers = n_distinct(customer_id),
      avg_product_price = mean(amount, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      revenue_share_pct = category_revenue / sum(category_revenue) * 100,
      sales_share_pct = category_sales / sum(category_sales) * 100,
      revenue_per_product = category_revenue / unique_products,
      customer_loyalty = unique_customers / category_sales
    ) %>%
    arrange(desc(category_revenue))
  
  # 3. Regional product preferences
  regional_preferences <- df %>%
    group_by(region, category) %>%
    summarise(
      regional_revenue = sum(amount, na.rm = TRUE),
      regional_sales = n(),
      .groups = "drop"
    ) %>%
    group_by(region) %>%
    mutate(
      regional_category_share = regional_revenue / sum(regional_revenue) * 100
    ) %>%
    ungroup() %>%
    arrange(region, desc(regional_category_share))
  
  # 4. Seasonal trends analysis
  if (analysis_period == "quarterly") {
    seasonal_analysis <- df %>%
      group_by(year, quarter, category) %>%
      summarise(
        period_revenue = sum(amount, na.rm = TRUE),
        period_sales = n(),
        .groups = "drop"
      ) %>%
      group_by(category) %>%
      mutate(
        revenue_growth = (period_revenue - lag(period_revenue)) / lag(period_revenue) * 100,
        sales_growth = (period_sales - lag(period_sales)) / lag(period_sales) * 100
      ) %>%
      ungroup()
  } else if (analysis_period == "monthly") {
    seasonal_analysis <- df %>%
      group_by(year, month, category) %>%
      summarise(
        period_revenue = sum(amount, na.rm = TRUE),
        period_sales = n(),
        .groups = "drop"
      ) %>%
      group_by(category) %>%
      mutate(
        revenue_growth = (period_revenue - lag(period_revenue)) / lag(period_revenue) * 100,
        sales_growth = (period_sales - lag(period_sales)) / lag(period_sales) * 100
      ) %>%
      ungroup()
  } else {
    # Annual analysis
    seasonal_analysis <- df %>%
      group_by(year, category) %>%
      summarise(
        period_revenue = sum(amount, na.rm = TRUE),
        period_sales = n(),
        .groups = "drop"
      ) %>%
      group_by(category) %>%
      mutate(
        revenue_growth = (period_revenue - lag(period_revenue)) / lag(period_revenue) * 100,
        sales_growth = (period_sales - lag(period_sales)) / lag(period_sales) * 100
      ) %>%
      ungroup()
  }
  
  # 5. Top performing products
  top_products <- product_metrics %>%
    arrange(desc(total_revenue)) %>%
    head(top_n_products) %>%
    mutate(
      rank = row_number(),
      performance_score = scale(total_revenue)[,1] + 
                         scale(total_sales)[,1] + 
                         scale(unique_customers)[,1]
    )
  
  # 6. Product lifecycle analysis
  product_lifecycle <- product_metrics %>%
    mutate(
      lifecycle_stage = case_when(
        days_on_market <= 30 ~ "New Launch",
        days_on_market <= 90 ~ "Growth",
        daily_avg_revenue >= quantile(daily_avg_revenue, 0.75, na.rm = TRUE) ~ "Mature High Performer",
        daily_avg_revenue >= quantile(daily_avg_revenue, 0.25, na.rm = TRUE) ~ "Mature Average",
        TRUE ~ "Declining"
      )
    ) %>%
    group_by(lifecycle_stage) %>%
    summarise(
      stage_products = n(),
      stage_revenue = sum(total_revenue, na.rm = TRUE),
      avg_performance = mean(daily_avg_revenue, na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      stage_revenue_share = stage_revenue / sum(stage_revenue) * 100
    )
  
  # 7. Market concentration analysis (Herfindahl-Hirschman Index)
  market_concentration <- product_metrics %>%
    group_by(category) %>%
    mutate(
      market_share = total_revenue / sum(total_revenue) * 100,
      market_share_squared = market_share^2
    ) %>%
    summarise(
      hhi_index = sum(market_share_squared, na.rm = TRUE),
      top_3_share = sum(head(sort(market_share, decreasing = TRUE), 3), na.rm = TRUE),
      .groups = "drop"
    ) %>%
    mutate(
      market_concentration_level = case_when(
        hhi_index < 1500 ~ "Competitive",
        hhi_index < 2500 ~ "Moderately Concentrated",
        TRUE ~ "Highly Concentrated"
      )
    )
  
  # Combine analyses into comprehensive result
  # For the main return, focus on category performance as it's most strategic
  main_results <- category_performance %>%
    mutate(
      analysis_type = "product_performance",
      analysis_timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ"),
      analysis_period = analysis_period
    )
  
  # Save detailed results to S3 for further analysis
  tryCatch({
    context$save_results(top_products, "product-performance/top_products.parquet")
    context$save_results(regional_preferences, "product-performance/regional_preferences.parquet")
    context$save_results(seasonal_analysis, "product-performance/seasonal_trends.parquet")
    context$save_results(product_lifecycle, "product-performance/lifecycle_analysis.parquet")
    context$save_results(market_concentration, "product-performance/market_concentration.parquet")
    context$log_message("INFO", "Detailed product analysis results saved to S3")
  }, error = function(e) {
    context$log_message("WARNING", paste("Failed to save detailed results:", e$message))
  })
  
  # Log summary statistics
  total_products <- nrow(product_metrics)
  total_categories <- nrow(category_performance)
  total_revenue <- sum(df$amount, na.rm = TRUE)
  top_category <- category_performance$category[1]
  
  context$log_message("INFO", "Product performance analysis completed",
                     total_products = total_products,
                     total_categories = total_categories,
                     total_revenue = total_revenue,
                     top_category = top_category,
                     analysis_period = analysis_period)
  
  return(main_results)
}

# For local testing
if (FALSE) {  # Set to TRUE for local testing
  # Mock context for local testing
  mock_context <- list(
    get_s3_data = function(path) {
      # Generate sample data for testing
      set.seed(42)
      regions <- c('us-east', 'us-west', 'us-central', 'us-south')
      categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports')
      
      n_records <- 1000
      data.frame(
        timestamp = as.POSIXct("2023-01-01") + runif(n_records) * as.numeric(as.POSIXct("2024-01-01") - as.POSIXct("2023-01-01")),
        customer_id = paste0('CUST_', sprintf('%06d', sample(1:500, n_records, replace = TRUE))),
        product_id = paste0('PROD_', sample(1000:9999, n_records, replace = TRUE)),
        amount = round(runif(n_records, 10, 500), 2),
        region = sample(regions, n_records, replace = TRUE),
        category = sample(categories, n_records, replace = TRUE),
        stringsAsFactors = FALSE
      )
    },
    
    save_results = function(df, path) {
      cat("Would save", nrow(df), "rows to", path, "\n")
    },
    
    log_message = function(level, message, ...) {
      cat("[", level, "] ", message, "\n")
      extra_args <- list(...)
      if (length(extra_args) > 0) {
        cat("  Additional info:", paste(names(extra_args), extra_args, sep = "=", collapse = ", "), "\n")
      }
    }
  )
  
  # Test the function
  test_event <- list(
    analysis_period = "quarterly",
    top_n_products = 10,
    category_filter = c()
  )
  
  result <- handler(test_event, mock_context)
  print("Sample Results:")
  print(head(result, 10))
}