# Pure R Lambda Handler for Analytics Functions
# Suppress package loading messages
suppressPackageStartupMessages({
  library(jsonlite)
  library(dplyr)
  library(lubridate)
  library(httr)
})

# Source the analytics script
source("/var/task/analytics_script.R")

# Helper function to log to stderr (not stdout)
log_stderr <- function(...) {
  cat(..., "\n", file = stderr())
}

# Extract parameters from various event formats
extract_params <- function(event) {
  # Handle API Gateway / Function URL format
  if (!is.null(event$body)) {
    body <- event$body
    if (is.character(body)) {
      tryCatch({
        return(fromJSON(body, simplifyVector = FALSE))
      }, error = function(e) {
        return(list())
      })
    } else if (is.list(body)) {
      return(body)
    }
    return(list())
  }
  
  # Handle direct invocation format - filter out Lambda metadata keys
  lambda_keys <- c("version", "routeKey", "rawPath", "rawQueryString", 
                   "headers", "requestContext", "isBase64Encoded")
  params <- event[!names(event) %in% lambda_keys]
  return(params)
}

# Lambda handler function
lambda_handler <- function(event_json, context_json = "{}") {
  tryCatch({
    # Parse JSON inputs
    event <- fromJSON(event_json, simplifyVector = FALSE)
    
    # Create mock context for workshop demonstration
    mock_context <- list(
      aws_request_id = paste0("workshop-", as.integer(Sys.time())),
      function_name = Sys.getenv("AWS_LAMBDA_FUNCTION_NAME", "workshop-r-function"),
      
      get_s3_data = function(path) {
        log_stderr("Loading sample data for workshop...")
        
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
        log_stderr("Workshop: Would save", nrow(df), "rows to S3 path:", path)
      },
      
      log_message = function(level, message, ...) {
        log_stderr("[", level, "] ", message)
        extra_args <- list(...)
        if (length(extra_args) > 0) {
          log_stderr("  Additional info:", paste(names(extra_args), extra_args, sep = "=", collapse = ", "))
        }
      }
    )
    
    # Check which function signature the script uses
    has_analyze <- exists("analyze", mode = "function")
    has_handler <- exists("handler", mode = "function")
    
    if (!has_analyze && !has_handler) {
      stop("Analytics script must define either 'analyze(df, params)' or 'handler(event, context)' function")
    }
    
    # Execute using appropriate signature
    if (has_analyze) {
      # New simplified signature for student templates
      log_stderr("[INFO] Using simplified analyze(df, params) signature")
      
      # Load data automatically
      df <- mock_context$get_s3_data("raw/sample-dataset/")
      
      # Extract parameters from event
      params <- extract_params(event)
      log_stderr("[INFO] Extracted parameters:", toJSON(params, auto_unbox = TRUE))
      
      # Call the student's analyze function
      result <- analyze(df, params)
    } else {
      # Legacy signature for existing functions
      log_stderr("[INFO] Using legacy handler(event, context) signature")
      result <- handler(event, mock_context)
    }
    
    # Return JSON response
    response <- list(
      statusCode = 200,
      body = toJSON(result, auto_unbox = TRUE, pretty = TRUE)
    )
    
    return(toJSON(response, auto_unbox = TRUE))
    
  }, error = function(e) {
    error_response <- list(
      statusCode = 500,
      body = toJSON(list(
        error = list(
          type = "R_Error",
          message = as.character(e),
          timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ")
        )
      ), auto_unbox = TRUE)
    )
    
    return(toJSON(error_response, auto_unbox = TRUE))
  })
}

# Main execution for Lambda
main <- function() {
  # Read event from environment or stdin
  event_json <- Sys.getenv("AWS_LAMBDA_EVENT", '{}')
  if (event_json == '{}') {
    # Try to read from stdin if no environment variable
    event_json <- paste(readLines(file("stdin")), collapse = "\n")
    if (length(event_json) == 0 || event_json == "") {
      event_json <- '{}'
    }
  }
  
  # Execute handler and output result
  result <- lambda_handler(event_json)
  cat(result)
}

# Execute if called directly
if (!interactive()) {
  main()
}