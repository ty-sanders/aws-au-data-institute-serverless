# R Lambda Handler Wrapper for Analytics Functions
# This module provides a standardized wrapper for R analytics functions,
# handling AWS integration, error handling, and result formatting.

library(jsonlite)
library(arrow)
library(dplyr)
library(aws.s3)
library(httr)

# Source the analytics script
source("/var/task/analytics_script.R")

# Analytics Handler Class (using R6 for OOP)
AnalyticsHandler <- function() {
  
  # Environment configuration
  data_bucket <- Sys.getenv("DATA_BUCKET_NAME", "")
  bedrock_agent_id <- Sys.getenv("BEDROCK_AGENT_ID", "")
  slack_webhook_secret <- Sys.getenv("SLACK_WEBHOOK_SECRET", "")
  log_level <- Sys.getenv("LOG_LEVEL", "INFO")
  function_name <- Sys.getenv("FUNCTION_NAME", "unknown")
  aws_region <- Sys.getenv("AWS_REGION", "us-east-1")
  
  # Logging function
  log_message <- function(level, message, ...) {
    log_entry <- list(
      timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ"),
      level = level,
      function_name = function_name,
      message = message,
      ...
    )
    cat(toJSON(log_entry, auto_unbox = TRUE), "\n")
  }
  
  # Load data from S3 using Arrow
  get_s3_data <- function(s3_path) {
    tryCatch({
      log_message("INFO", paste("Loading data from S3:", s3_path))
      
      # Parse S3 path
      if (!startsWith(s3_path, "s3://")) {
        s3_path <- paste0("s3://", data_bucket, "/", s3_path)
      }
      
      # Use Arrow to read from S3
      df <- read_parquet(s3_path)
      
      log_message("INFO", "Data loaded successfully", 
                 rows = nrow(df), columns = ncol(df))
      
      return(df)
      
    }, error = function(e) {
      log_message("ERROR", paste("Failed to load data from S3:", e$message),
                 s3_path = s3_path)
      stop(e)
    })
  }
  
  # Save results to S3
  save_results <- function(df, output_path) {
    tryCatch({
      # Ensure output path is in processed/ prefix
      if (!startsWith(output_path, "processed/")) {
        output_path <- paste0("processed/", output_path)
      }
      
      log_message("INFO", paste("Saving results to S3:", output_path))
      
      # Create temporary file
      temp_file <- tempfile(fileext = ".parquet")
      write_parquet(df, temp_file)
      
      # Upload to S3
      put_object(
        file = temp_file,
        object = output_path,
        bucket = data_bucket,
        region = aws_region
      )
      
      # Clean up
      unlink(temp_file)
      
      s3_url <- paste0("s3://", data_bucket, "/", output_path)
      log_message("INFO", "Results saved successfully", s3_url = s3_url)
      
      return(s3_url)
      
    }, error = function(e) {
      log_message("ERROR", paste("Failed to save results:", e$message),
                 output_path = output_path)
      stop(e)
    })
  }
  
  # Generate AI summary using Bedrock (simplified for R)
  get_bedrock_summary <- function(df) {
    if (bedrock_agent_id == "") {
      return(NULL)
    }
    
    tryCatch({
      # Prepare data summary
      summary_data <- list(
        shape = c(nrow(df), ncol(df)),
        columns = colnames(df),
        sample_rows = head(df, 5),
        statistics = list()
      )
      
      # Add basic statistics for numeric columns
      numeric_cols <- names(df)[sapply(df, is.numeric)]
      for (col in numeric_cols) {
        summary_data$statistics[[col]] <- summary(df[[col]])
      }
      
      # For now, return a simple summary (Bedrock integration would require more setup)
      paste("Data analysis complete. Processed", nrow(df), "rows with", 
            ncol(df), "columns. Key numeric columns:", 
            paste(numeric_cols, collapse = ", "))
      
    }, error = function(e) {
      log_message("WARNING", paste("Failed to generate Bedrock summary:", e$message))
      return(NULL)
    })
  }
  
  # Send Slack notification
  send_slack_notification <- function(results, ai_summary = NULL) {
    if (slack_webhook_secret == "") {
      return()
    }
    
    tryCatch({
      # For now, just log that we would send to Slack
      # Full implementation would require AWS SDK for R to get secret
      log_message("INFO", "Slack notification would be sent here",
                 rows = results$metadata$rows,
                 execution_time = results$metadata$execution_time_ms)
      
    }, error = function(e) {
      log_message("WARNING", paste("Failed to send Slack notification:", e$message))
    })
  }
  
  # Execute analytics function
  execute_analytics <- function(event) {
    start_time <- Sys.time()
    
    tryCatch({
      log_message("INFO", "Starting analytics execution")
      
      # Check if analytics script has the required handler function
      if (!exists("handler", mode = "function")) {
        stop("Analytics script must define a 'handler' function")
      }
      
      # Execute the analytics function
      result <- handler(event, list(
        get_s3_data = get_s3_data,
        save_results = save_results,
        log_message = log_message
      ))
      
      # Ensure result is a data frame
      if (!is.data.frame(result)) {
        stop("Analytics function must return a data frame")
      }
      
      execution_time <- as.numeric(difftime(Sys.time(), start_time, units = "secs")) * 1000
      
      # Prepare response
      response <- list(
        statusCode = 200,
        body = list(
          results = result,
          metadata = list(
            rows = nrow(result),
            columns = colnames(result),
            execution_time_ms = execution_time,
            function_name = function_name,
            timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ")
          )
        )
      )
      
      # Generate AI summary
      ai_summary <- get_bedrock_summary(result)
      if (!is.null(ai_summary)) {
        response$body$ai_summary <- ai_summary
      }
      
      # Send Slack notification
      send_slack_notification(response$body, ai_summary)
      
      log_message("INFO", "Analytics execution completed successfully",
                 execution_time_ms = execution_time, rows = nrow(result))
      
      return(response)
      
    }, error = function(e) {
      execution_time <- as.numeric(difftime(Sys.time(), start_time, units = "secs")) * 1000
      
      log_message("ERROR", "Analytics execution failed",
                 error = e$message, execution_time_ms = execution_time)
      
      return(list(
        statusCode = 500,
        body = list(
          error = list(
            type = "R_Error",
            message = e$message,
            execution_time_ms = execution_time,
            function_name = function_name,
            timestamp = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ")
          )
        )
      ))
    })
  }
  
  # Return handler functions
  list(
    execute_analytics = execute_analytics,
    get_s3_data = get_s3_data,
    save_results = save_results,
    log_message = log_message
  )
}

# Main handler function
handler <- function(event, context) {
  analytics_handler <- AnalyticsHandler()
  return(analytics_handler$execute_analytics(event))
}