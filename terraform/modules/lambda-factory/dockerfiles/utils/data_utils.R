# Data processing utilities for R Lambda analytics functions

library(dplyr)
library(arrow)
library(lubridate)

# Filter DataFrame by date range
filter_by_date_range <- function(df, date_column, start_date = NULL, end_date = NULL) {
  if (!is.null(start_date)) {
    df <- df %>% filter(!!sym(date_column) >= as.Date(start_date))
  }
  if (!is.null(end_date)) {
    df <- df %>% filter(!!sym(date_column) <= as.Date(end_date))
  }
  return(df)
}

# Aggregate DataFrame by specified columns
aggregate_by_columns <- function(df, group_by, agg_columns) {
  result <- df %>% group_by(across(all_of(group_by)))
  
  for (col in names(agg_columns)) {
    agg_func <- agg_columns[[col]]
    
    if (agg_func == "sum") {
      result <- result %>% mutate(!!paste0(col, "_sum") := sum(!!sym(col), na.rm = TRUE))
    } else if (agg_func == "mean") {
      result <- result %>% mutate(!!paste0(col, "_mean") := mean(!!sym(col), na.rm = TRUE))
    } else if (agg_func == "count") {
      result <- result %>% mutate(!!paste0(col, "_count") := n())
    } else if (agg_func == "max") {
      result <- result %>% mutate(!!paste0(col, "_max") := max(!!sym(col), na.rm = TRUE))
    } else if (agg_func == "min") {
      result <- result %>% mutate(!!paste0(col, "_min") := min(!!sym(col), na.rm = TRUE))
    }
  }
  
  return(result %>% summarise(across(everything(), first), .groups = "drop"))
}

# Add time-based features to DataFrame
add_time_features <- function(df, timestamp_column) {
  df %>%
    mutate(
      year = year(!!sym(timestamp_column)),
      month = month(!!sym(timestamp_column)),
      day = day(!!sym(timestamp_column)),
      weekday = wday(!!sym(timestamp_column)),
      hour = hour(!!sym(timestamp_column)),
      quarter = quarter(!!sym(timestamp_column))
    )
}

# Calculate percentiles for a numeric column
calculate_percentiles <- function(df, column, percentiles = c(0.25, 0.5, 0.75, 0.95)) {
  values <- df[[column]]
  result <- list()
  
  for (p in percentiles) {
    result[[paste0("p", as.integer(p * 100))]] <- quantile(values, p, na.rm = TRUE)
  }
  
  return(result)
}

# Detect outliers in a numeric column
detect_outliers <- function(df, column, method = "iqr") {
  if (method == "iqr") {
    q1 <- quantile(df[[column]], 0.25, na.rm = TRUE)
    q3 <- quantile(df[[column]], 0.75, na.rm = TRUE)
    iqr <- q3 - q1
    lower_bound <- q1 - 1.5 * iqr
    upper_bound <- q3 + 1.5 * iqr
    
    df[[paste0(column, "_outlier")]] <- (df[[column]] < lower_bound) | (df[[column]] > upper_bound)
  }
  
  return(df)
}

# Create summary statistics for DataFrame
create_summary_stats <- function(df, numeric_columns = NULL) {
  if (is.null(numeric_columns)) {
    numeric_columns <- names(df)[sapply(df, is.numeric)]
  }
  
  summary <- list(
    total_rows = nrow(df),
    total_columns = ncol(df),
    numeric_columns = length(numeric_columns),
    column_stats = list()
  )
  
  for (col in numeric_columns) {
    values <- df[[col]]
    summary$column_stats[[col]] <- list(
      count = sum(!is.na(values)),
      mean = mean(values, na.rm = TRUE),
      std = sd(values, na.rm = TRUE),
      min = min(values, na.rm = TRUE),
      max = max(values, na.rm = TRUE),
      q25 = quantile(values, 0.25, na.rm = TRUE),
      median = median(values, na.rm = TRUE),
      q75 = quantile(values, 0.75, na.rm = TRUE)
    )
  }
  
  return(summary)
}

# Convert data frame to summary table string
dataframe_to_summary_table <- function(df, max_rows = 10) {
  rows <- nrow(df)
  cols <- ncol(df)
  
  summary <- paste0("DataFrame Summary:\n")
  summary <- paste0(summary, "Rows: ", format_large_number(rows), ", Columns: ", cols, "\n\n")
  
  # Column information
  summary <- paste0(summary, "Columns:\n")
  for (col in names(df)) {
    col_type <- class(df[[col]])[1]
    summary <- paste0(summary, "  ", col, ": ", col_type, "\n")
  }
  
  # Sample data
  if (rows > 0) {
    sample_rows <- min(max_rows, rows)
    summary <- paste0(summary, "\nSample Data (first ", sample_rows, " rows):\n")
    sample_df <- head(df, sample_rows)
    summary <- paste0(summary, capture.output(print(sample_df)), collapse = "\n")
  }
  
  return(summary)
}

# Format large numbers with appropriate suffixes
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

# Format currency values
format_currency <- function(value, currency = "USD") {
  if (currency == "USD") {
    return(paste0("$", format(value, big.mark = ",", nsmall = 2)))
  } else {
    return(paste0(format(value, big.mark = ",", nsmall = 2), " ", currency))
  }
}

# Format percentage values
format_percentage <- function(value, decimal_places = 2) {
  return(paste0(round(value * 100, decimal_places), "%"))
}