#!/bin/bash

# Simplified Bootstrap script for R Lambda runtime (Workshop Version)
# This is a simplified version for educational purposes

set -euo pipefail

# Set R environment variables
export R_HOME=/opt/R
export PATH=${R_HOME}/bin:${PATH}
export LD_LIBRARY_PATH=${R_HOME}/lib:${LD_LIBRARY_PATH}
export R_COMPILE_PKGS=0
export R_DISABLE_HTTPD=1
export OMP_NUM_THREADS=1

# For workshop purposes, we'll use a simplified handler approach
# In production, you'd implement the full Lambda Runtime API

exec /opt/R/bin/Rscript -e "
# Load required libraries
suppressPackageStartupMessages({
  library(jsonlite)
  library(dplyr)
  library(lubridate)
})

# Source the handler
source('/var/task/handler.R')

# For workshop demonstration, create a sample event
sample_event <- list(
  analysis_period = 'quarterly',
  top_n_products = 10,
  category_filter = c()
)

# Create a mock context for workshop
mock_context <- list(
  aws_request_id = paste0('workshop-', as.integer(Sys.time())),
  function_name = Sys.getenv('AWS_LAMBDA_FUNCTION_NAME', 'workshop-function'),
  
  # Mock S3 data access for workshop
  get_s3_data = function(path) {
    cat('Loading sample data for workshop...\\n')
    
    # Generate sample data for workshop demonstration
    set.seed(42)
    regions <- c('us-east', 'us-west', 'us-central', 'us-south')
    categories <- c('Electronics', 'Clothing', 'Home & Garden', 'Books', 'Sports')
    
    n_records <- 1000
    data.frame(
      timestamp = as.POSIXct('2023-01-01') + runif(n_records) * as.numeric(as.POSIXct('2024-01-01') - as.POSIXct('2023-01-01')),
      customer_id = paste0('CUST_', sprintf('%06d', sample(1:500, n_records, replace = TRUE))),
      product_id = paste0('PROD_', sample(1000:9999, n_records, replace = TRUE)),
      amount = round(runif(n_records, 10, 500), 2),
      region = sample(regions, n_records, replace = TRUE),
      category = sample(categories, n_records, replace = TRUE),
      stringsAsFactors = FALSE
    )
  },
  
  save_results = function(df, path) {
    cat('Workshop: Would save', nrow(df), 'rows to S3 path:', path, '\\n')
  },
  
  log_message = function(level, message, ...) {
    cat('[', level, '] ', message, '\\n')
    extra_args <- list(...)
    if (length(extra_args) > 0) {
      cat('  Additional info:', paste(names(extra_args), extra_args, sep = '=', collapse = ', '), '\\n')
    }
  }
)

cat('Starting R analytics function for workshop...\\n')

# Execute the handler
tryCatch({
  result <- handler(sample_event, mock_context)
  
  # Output results in JSON format
  cat('\\n=== WORKSHOP RESULTS ===\\n')
  cat(toJSON(result, auto_unbox = TRUE, pretty = TRUE))
  cat('\\n========================\\n')
  
}, error = function(e) {
  cat('Error executing handler:', e$message, '\\n')
  quit(status = 1)
})

cat('Workshop R function completed successfully\\n')
"