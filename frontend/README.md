# Analytics Dashboard - R Shiny App

A simple R Shiny dashboard to run and visualize results from the serverless analytics functions.

## Prerequisites

Install required R packages:

```r
install.packages(c("shiny", "httr", "jsonlite", "DT", "shinythemes"))
```

## Running the App

From the project root directory:

```r
shiny::runApp("frontend")
```

Or from RStudio, open `frontend/app.R` and click "Run App".

## Features

- **Function List**: Shows all available Lambda functions with their runtime (Python/R)
- **One-Click Execution**: Click "Run" to execute any function
- **Parameter Support**: Pass custom JSON parameters to functions
- **Results Table**: Interactive, sortable, searchable data table
- **CSV Export**: Download results as CSV

## Updating Function URLs

If Lambda function URLs change after redeployment, update the `FUNCTIONS` list at the top of `app.R`.

Get current URLs with:
```bash
cd terraform && terraform output lambda_function_urls
```

## Screenshot

The dashboard shows:
- Left sidebar: List of available functions with Run buttons
- Right panel: Results displayed in an interactive table
- Parameter input: JSON field for custom parameters

## Example Parameters

```json
{"region": "us-east", "top_n": 5}
```

```json
{"category": "Electronics", "min_amount": 100}
```
