# Load required libraries
library(jsonlite)
library(dplyr)
library(lubridate)

# Source the analytics script
source("/var/task/analytics_script.R")

# Create sample event and context for workshop
sample_event <- list(
  analysis_period = "quarterly",
  top_n_products = 10,
  category_filter = c()
)

# Create mock context
mock_context <- list(
  aws_request_id = paste0("workshop-", as.integer(Sys.time())),
  function_name = Sys.getenv("AWS_LAMBDA_FUNCTION_NAME", "workshop-function"),
  
  get_s3_data = function(path) {
    cat("Loading sample data for workshop...\n")
    
    # Generate sample data for workshop demonstration
    set.seed(42)
    regions <- c("us-east", "us-west", "us-central", "us-south")
    categories <- c("Electronics", "Clothing", "Home & Garden", "Books", "Sports")
    
    n_records <- 1000
    data.frame(
      timestamp = as.POSIXct("2023-01-01") + runif(n_records) * as.numeric(as.POSIXct("2024-01-01") - as.POSIXct("2023-01-01")),
      customer_id = paste0("CUST_", sprintf("%06d", sample(1:500, n_records, replace = TRUE))),
      product_id = paste0("PROD_", sample(1000:9999, n_records, replace = TRUE)),
      amount = round(runif(n_records, 10, 500), 2),
      region = sample(regions, n_records, replace = TRUE),
      category = sample(categories, n_records, replace = TRUE),
      stringsAsFactors = FALSE
    )
  },
  
  save_results = function(df, path) {
    cat("Workshop: Would save", nrow(df), "rows to S3 path:", path, "\n")
  },
  
  log_message = function(level, message, ...) {
    cat("[", level, "] ", message, "\n")
    extra_args <- list(...)
    if (length(extra_args) > 0) {
      cat("  Additional info:", paste(names(extra_args), extra_args, sep = "=", collapse = ", "), "\n")
    }
  }
)

# Execute the handler
result <- handler(sample_event, mock_context)

# Output results in JSON format
cat(toJSON(result, auto_unbox = TRUE, pretty = TRUE))