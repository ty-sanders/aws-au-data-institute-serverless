# Time Series Forecasting Function
#
# Performs sales forecasting using statistical models, trend decomposition,
# and confidence interval calculations for business planning.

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
  context$log_message("INFO", "Starting time series forecasting analysis", event = event)
  
  # Extract parameters from event
  forecast_horizon <- if (is.null(event$forecast_horizon)) 90 else event$forecast_horizon  # days
  aggregation_level <- if (is.null(event$aggregation_level)) "daily" else event$aggregation_level  # daily, weekly, monthly
  confidence_level <- if (is.null(event$confidence_level)) 0.95 else event$confidence_level
  include_seasonality <- if (is.null(event$include_seasonality)) TRUE else event$include_seasonality
  forecast_by <- if (is.null(event$forecast_by)) "total" else event$forecast_by  # total, category, region
  
  # Load sample dataset from S3
  df <- context$get_s3_data("raw/sample-dataset/")
  
  context$log_message("INFO", paste("Loaded", nrow(df), "transactions for forecasting"))
  
  # Prepare time series data based on aggregation level
  if (aggregation_level == "daily") {
    ts_data <- df %>%
      mutate(date = as.Date(timestamp)) %>%
      group_by(date, if (forecast_by == "category") category else if (forecast_by == "region") region else NULL) %>%
      summarise(
        revenue = sum(amount, na.rm = TRUE),
        transactions = n(),
        unique_customers = n_distinct(customer_id),
        .groups = "drop"
      )
  } else if (aggregation_level == "weekly") {
    ts_data <- df %>%
      mutate(
        year = year(timestamp),
        week = week(timestamp),
        date = as.Date(paste(year, week, 1, sep = "-"), format = "%Y-%U-%u")
      ) %>%
      group_by(date, if (forecast_by == "category") category else if (forecast_by == "region") region else NULL) %>%
      summarise(
        revenue = sum(amount, na.rm = TRUE),
        transactions = n(),
        unique_customers = n_distinct(customer_id),
        .groups = "drop"
      )
  } else {  # monthly
    ts_data <- df %>%
      mutate(
        year = year(timestamp),
        month = month(timestamp),
        date = as.Date(paste(year, month, "01", sep = "-"))
      ) %>%
      group_by(date, if (forecast_by == "category") category else if (forecast_by == "region") region else NULL) %>%
      summarise(
        revenue = sum(amount, na.rm = TRUE),
        transactions = n(),
        unique_customers = n_distinct(customer_id),
        .groups = "drop"
      )
  }
  
  # Ensure complete time series (fill missing dates with zeros)
  if (forecast_by == "total") {
    date_range <- seq(from = min(ts_data$date), to = max(ts_data$date), by = "day")
    complete_dates <- data.frame(date = date_range)
    ts_data <- complete_dates %>%
      left_join(ts_data, by = "date") %>%
      mutate(
        revenue = ifelse(is.na(revenue), 0, revenue),
        transactions = ifelse(is.na(transactions), 0, transactions),
        unique_customers = ifelse(is.na(unique_customers), 0, unique_customers)
      )
  }
  
  context$log_message("INFO", paste("Prepared time series with", nrow(ts_data), "data points"))
  
  # Perform forecasting based on the specified grouping
  if (forecast_by == "total") {
    forecast_results <- perform_single_forecast(ts_data, forecast_horizon, confidence_level, 
                                              include_seasonality, aggregation_level, context)
  } else {
    # Group forecasting
    grouping_var <- if (forecast_by == "category") "category" else "region"
    groups <- unique(ts_data[[grouping_var]])
    
    forecast_results <- data.frame()
    for (group in groups) {
      group_data <- ts_data %>% filter(!!sym(grouping_var) == group)
      
      if (nrow(group_data) >= 10) {  # Minimum data points for forecasting
        group_forecast <- perform_single_forecast(group_data, forecast_horizon, confidence_level,
                                                 include_seasonality, aggregation_level, context)
        group_forecast[[grouping_var]] <- group
        forecast_results <- rbind(forecast_results, group_forecast)
      } else {
        context$log_message("WARNING", paste("Insufficient data for", grouping_var, group))
      }
    }
  }
  
  # Calculate forecast accuracy metrics on historical data
  accuracy_metrics <- calculate_forecast_accuracy(ts_data, aggregation_level, context)
  
  # Generate forecast summary
  forecast_summary <- forecast_results %>%
    summarise(
      total_forecast_periods = n(),
      avg_forecasted_revenue = mean(forecasted_revenue, na.rm = TRUE),
      total_forecasted_revenue = sum(forecasted_revenue, na.rm = TRUE),
      forecast_trend = case_when(
        mean(forecasted_revenue, na.rm = TRUE) > mean(tail(ts_data$revenue, 30), na.rm = TRUE) ~ "Growing",
        mean(forecasted_revenue, na.rm = TRUE) < mean(tail(ts_data$revenue, 30), na.rm = TRUE) * 0.95 ~ "Declining",
        TRUE ~ "Stable"
      ),
      confidence_level = confidence_level,
      .groups = "drop"
    )
  
  # Add metadata to results
  main_results <- forecast_summary %>%
    mutate(
      analysis_type = "time_series_forecast",
      analysis_timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ"),
      forecast_horizon_days = forecast_horizon,
      aggregation_level = aggregation_level,
      forecast_by = forecast_by,
      include_seasonality = include_seasonality
    )
  
  # Save detailed results to S3
  tryCatch({
    context$save_results(forecast_results, "time-series-forecast/detailed_forecasts.parquet")
    context$save_results(accuracy_metrics, "time-series-forecast/accuracy_metrics.parquet")
    
    # Save historical data with trends
    historical_with_trends <- ts_data %>%
      arrange(date) %>%
      mutate(
        revenue_ma_7 = sapply(seq_len(nrow(.)), function(i) {
          start_idx <- max(1, i - 6)
          mean(revenue[start_idx:i], na.rm = TRUE)
        }),
        revenue_trend = revenue - lag(revenue, 1),
        revenue_pct_change = (revenue - lag(revenue, 1)) / lag(revenue, 1) * 100
      )
    
    context$save_results(historical_with_trends, "time-series-forecast/historical_trends.parquet")
    context$log_message("INFO", "Time series forecast results saved to S3")
  }, error = function(e) {
    context$log_message("WARNING", paste("Failed to save detailed results:", e$message))
  })
  
  # Log summary statistics
  total_forecast_revenue <- forecast_summary$total_forecasted_revenue
  forecast_trend <- forecast_summary$forecast_trend
  historical_avg <- mean(ts_data$revenue, na.rm = TRUE)
  
  context$log_message("INFO", "Time series forecasting completed",
                     forecast_horizon_days = forecast_horizon,
                     total_forecast_revenue = total_forecast_revenue,
                     forecast_trend = forecast_trend,
                     historical_avg_revenue = historical_avg,
                     aggregation_level = aggregation_level)
  
  return(main_results)
}

# Helper function to perform forecasting for a single time series
perform_single_forecast <- function(ts_data, forecast_horizon, confidence_level, 
                                  include_seasonality, aggregation_level, context) {
  
  # Sort data by date
  ts_data <- ts_data %>% arrange(date)
  
  # Simple trend-based forecasting (linear regression)
  ts_data$time_index <- seq_len(nrow(ts_data))
  
  # Fit linear model
  if (include_seasonality && aggregation_level == "daily" && nrow(ts_data) >= 14) {
    # Add day of week seasonality for daily data
    ts_data$day_of_week <- wday(ts_data$date)
    model <- lm(revenue ~ time_index + factor(day_of_week), data = ts_data)
  } else if (include_seasonality && aggregation_level == "monthly" && nrow(ts_data) >= 24) {
    # Add month seasonality for monthly data
    ts_data$month <- month(ts_data$date)
    model <- lm(revenue ~ time_index + factor(month), data = ts_data)
  } else {
    # Simple linear trend
    model <- lm(revenue ~ time_index, data = ts_data)
  }
  
  # Generate forecast dates
  last_date <- max(ts_data$date)
  if (aggregation_level == "daily") {
    forecast_dates <- seq(from = last_date + 1, by = "day", length.out = forecast_horizon)
  } else if (aggregation_level == "weekly") {
    forecast_dates <- seq(from = last_date + 7, by = "week", length.out = forecast_horizon)
  } else {  # monthly
    forecast_dates <- seq(from = last_date + months(1), by = "month", length.out = forecast_horizon)
  }
  
  # Create forecast data frame
  forecast_df <- data.frame(
    date = forecast_dates,
    time_index = seq(from = nrow(ts_data) + 1, length.out = forecast_horizon)
  )
  
  # Add seasonal components if included
  if (include_seasonality && aggregation_level == "daily" && "day_of_week" %in% names(ts_data)) {
    forecast_df$day_of_week <- wday(forecast_df$date)
  } else if (include_seasonality && aggregation_level == "monthly" && "month" %in% names(ts_data)) {
    forecast_df$month <- month(forecast_df$date)
  }
  
  # Generate predictions with confidence intervals
  predictions <- predict(model, newdata = forecast_df, interval = "prediction", level = confidence_level)
  
  # Combine forecast results
  forecast_results <- data.frame(
    forecast_date = forecast_dates,
    forecasted_revenue = pmax(predictions[, "fit"], 0),  # Ensure non-negative forecasts
    lower_bound = pmax(predictions[, "lwr"], 0),
    upper_bound = pmax(predictions[, "upr"], 0),
    forecast_period = seq_len(forecast_horizon)
  )
  
  return(forecast_results)
}

# Helper function to calculate forecast accuracy metrics
calculate_forecast_accuracy <- function(ts_data, aggregation_level, context) {
  
  if (nrow(ts_data) < 20) {
    context$log_message("WARNING", "Insufficient data for accuracy calculation")
    return(data.frame(
      metric = c("MAE", "MAPE", "RMSE"),
      value = c(NA, NA, NA),
      description = c("Mean Absolute Error", "Mean Absolute Percentage Error", "Root Mean Square Error")
    ))
  }
  
  # Use last 20% of data for validation
  n_total <- nrow(ts_data)
  n_train <- floor(n_total * 0.8)
  n_test <- n_total - n_train
  
  train_data <- ts_data[1:n_train, ]
  test_data <- ts_data[(n_train + 1):n_total, ]
  
  # Fit model on training data
  train_data$time_index <- seq_len(nrow(train_data))
  model <- lm(revenue ~ time_index, data = train_data)
  
  # Predict on test data
  test_data$time_index <- seq(from = nrow(train_data) + 1, length.out = nrow(test_data))
  predictions <- predict(model, newdata = test_data)
  predictions <- pmax(predictions, 0)  # Ensure non-negative
  
  # Calculate accuracy metrics
  actual <- test_data$revenue
  mae <- mean(abs(actual - predictions), na.rm = TRUE)
  mape <- mean(abs((actual - predictions) / pmax(actual, 1)) * 100, na.rm = TRUE)  # Avoid division by zero
  rmse <- sqrt(mean((actual - predictions)^2, na.rm = TRUE))
  
  accuracy_metrics <- data.frame(
    metric = c("MAE", "MAPE", "RMSE", "R_squared"),
    value = c(mae, mape, rmse, summary(model)$r.squared),
    description = c(
      "Mean Absolute Error",
      "Mean Absolute Percentage Error", 
      "Root Mean Square Error",
      "R-squared (explained variance)"
    )
  )
  
  return(accuracy_metrics)
}

# For local testing
if (FALSE) {  # Set to TRUE for local testing
  # Mock context for local testing
  mock_context <- list(
    get_s3_data = function(path) {
      # Generate sample time series data
      set.seed(42)
      regions <- c('us-east', 'us-west', 'us-central', 'us-south')
      categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports')
      
      # Generate 365 days of data with trend and seasonality
      dates <- seq(from = as.POSIXct("2023-01-01"), to = as.POSIXct("2023-12-31"), by = "day")
      n_records_per_day <- sample(50:200, length(dates), replace = TRUE)
      
      data_list <- list()
      for (i in seq_along(dates)) {
        n_records <- n_records_per_day[i]
        # Add weekly seasonality (higher on weekends)
        weekend_multiplier <- ifelse(wday(dates[i]) %in% c(1, 7), 1.3, 1.0)
        # Add trend (growing over time)
        trend_multiplier <- 1 + (i / length(dates)) * 0.2
        
        daily_data <- data.frame(
          timestamp = dates[i] + runif(n_records) * 86400,  # Random times within the day
          customer_id = paste0('CUST_', sprintf('%06d', sample(1:1000, n_records, replace = TRUE))),
          product_id = paste0('PROD_', sample(1000:9999, n_records, replace = TRUE)),
          amount = round(runif(n_records, 10, 500) * weekend_multiplier * trend_multiplier, 2),
          region = sample(regions, n_records, replace = TRUE),
          category = sample(categories, n_records, replace = TRUE),
          stringsAsFactors = FALSE
        )
        data_list[[i]] <- daily_data
      }
      
      do.call(rbind, data_list)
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
    forecast_horizon = 30,
    aggregation_level = "daily",
    confidence_level = 0.95,
    include_seasonality = TRUE,
    forecast_by = "total"
  )
  
  result <- handler(test_event, mock_context)
  print("Forecast Results:")
  print(result)
}