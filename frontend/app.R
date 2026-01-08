# Analytics Dashboard - R Shiny App
# Run with: shiny::runApp("frontend")

library(shiny)
library(httr)
library(jsonlite)

# Optional packages - use if available
has_DT <- requireNamespace("DT", quietly = TRUE)
has_themes <- requireNamespace("shinythemes", quietly = TRUE)

# Lambda function URLs - update these after deployment
FUNCTIONS <- list(
  "Customer Segmentation" = list(
    url = "https://hmy7lgrqqsyuaikbw3a7sb7ula0jrpwa.lambda-url.us-east-1.on.aws/",
    runtime = "Python",
    description = "Segments customers by purchase behavior using RFM analysis"
  ),
  "Sales Analysis" = list(
    url = "https://h5byqzttzi4unfhmkvf6ig35hu0qevev.lambda-url.us-east-1.on.aws/",
    runtime = "Python",
    description = "Analyzes sales trends and patterns"
  ),
  "Category Summary" = list(
    url = "https://ubeb7j3twmhy4kfzrp7zukcbim0afuyr.lambda-url.us-east-1.on.aws/",
    runtime = "Python",
    description = "Summary statistics by product category"
  ),
  "Product Performance" = list(
    url = "https://zudaeck2cfxplaabmx2cddxlcq0hzals.lambda-url.us-east-1.on.aws/",
    runtime = "R",
    description = "Analyzes product performance metrics"
  ),
  "Regional Summary" = list(
    url = "https://pgdgwj32b4vaw76fdekywc63pa0plvsn.lambda-url.us-east-1.on.aws/",
    runtime = "R",
    description = "Summary statistics by geographic region"
  ),
  "Time Series Forecast" = list(
    url = "https://uqbdpbezpw6ldepcts5xmptv7i0nmdoj.lambda-url.us-east-1.on.aws/",
    runtime = "R",
    description = "Time series analysis and forecasting"
  ),
  "Regional & Product Summary" = list(
    url = "https://ghdkq7nis5jl6knrpns3iqwt2y0gkvbz.lambda-url.us-east-1.on.aws/",
    runtime = "R",
    description = "Combined regional and product analysis"
  )
)

# UI
ui <- fluidPage(
  # Use theme if available
  theme = if(has_themes) shinythemes::shinytheme("flatly") else NULL,
  
  # Custom CSS
  tags$head(
    tags$style(HTML("
      .function-card {
        border: 1px solid #ddd;
        border-radius: 8px;
        padding: 15px;
        margin-bottom: 15px;
        background: white;
        box-shadow: 0 2px 4px rgba(0,0,0,0.1);
      }
      .function-card:hover {
        box-shadow: 0 4px 8px rgba(0,0,0,0.15);
      }
      .runtime-badge {
        display: inline-block;
        padding: 3px 8px;
        border-radius: 4px;
        font-size: 12px;
        font-weight: bold;
      }
      .runtime-python { background: #3776ab; color: white; }
      .runtime-r { background: #276DC3; color: white; }
      .results-panel {
        background: #f8f9fa;
        border-radius: 8px;
        padding: 20px;
        margin-top: 20px;
      }
      .execution-time {
        color: #6c757d;
        font-size: 14px;
      }
    "))
  ),
  
  titlePanel(
    div(
      h2("🔬 Data Lake Analytics Dashboard", style = "margin-bottom: 5px;"),
      p("Run serverless analytics functions on your data lake", 
        style = "color: #6c757d; font-size: 14px; margin-top: 0;")
    )
  ),
  
  sidebarLayout(
    sidebarPanel(
      width = 4,
      h4("Available Functions"),
      hr(),
      uiOutput("function_list"),
      hr(),
      h5("Optional Parameters"),
      textAreaInput("params_json", "JSON Parameters:", 
                    value = "{}", rows = 3,
                    placeholder = '{"region": "us-east", "top_n": 5}'),
      helpText("Enter parameters as JSON. Leave {} for defaults.")
    ),
    
    mainPanel(
      width = 8,
      conditionalPanel(
        condition = "output.has_results",
        div(class = "results-panel",
          h4(textOutput("result_title")),
          div(class = "execution-time", textOutput("execution_info")),
          hr(),
          if(has_DT) DT::DTOutput("results_table") else tableOutput("results_table_simple"),
          hr(),
          downloadButton("download_csv", "Download CSV", class = "btn-success")
        )
      ),
      conditionalPanel(
        condition = "!output.has_results",
        div(style = "text-align: center; padding: 60px; color: #6c757d;",
          h4("👈 Select a function to run"),
          p("Click 'Run' on any function to see results here")
        )
      )
    )
  )
)

# Server
server <- function(input, output, session) {
  
  # Reactive values
  results <- reactiveVal(NULL)
  current_function <- reactiveVal(NULL)
  execution_time <- reactiveVal(NULL)
  
  # Generate function cards
  output$function_list <- renderUI({
    cards <- lapply(names(FUNCTIONS), function(name) {
      func <- FUNCTIONS[[name]]
      runtime_class <- if(func$runtime == "Python") "runtime-python" else "runtime-r"
      
      div(class = "function-card",
        div(
          span(class = paste("runtime-badge", runtime_class), func$runtime),
          style = "float: right;"
        ),
        h5(name, style = "margin-top: 0;"),
        p(func$description, style = "color: #6c757d; font-size: 13px; margin-bottom: 10px;"),
        actionButton(
          inputId = paste0("run_", gsub("[^a-zA-Z0-9]", "_", name)),
          label = "Run",
          class = "btn-primary btn-sm"
        )
      )
    })
    do.call(tagList, cards)
  })
  
  # Create observers for each function button
  observe({
    lapply(names(FUNCTIONS), function(name) {
      btn_id <- paste0("run_", gsub("[^a-zA-Z0-9]", "_", name))
      
      observeEvent(input[[btn_id]], {
        func <- FUNCTIONS[[name]]
        current_function(name)
        
        # Parse parameters
        params <- tryCatch({
          fromJSON(input$params_json)
        }, error = function(e) {
          list()
        })
        
        # Show loading notification
        showNotification(paste("Running", name, "..."), type = "message", duration = NULL, id = "loading")
        
        # Call Lambda function
        start_time <- Sys.time()
        
        tryCatch({
          response <- POST(
            url = func$url,
            body = toJSON(params, auto_unbox = TRUE),
            content_type_json(),
            timeout(120)
          )
          
          end_time <- Sys.time()
          execution_time(round(as.numeric(difftime(end_time, start_time, units = "secs")), 2))
          
          # Parse response
          content <- content(response, "text", encoding = "UTF-8")
          data <- fromJSON(content)
          
          # Handle different response formats
          if (!is.null(data$results)) {
            results(as.data.frame(data$results))
          } else if (!is.null(data$body)) {
            body_data <- fromJSON(data$body)
            results(as.data.frame(body_data))
          } else if (is.data.frame(data)) {
            results(data)
          } else {
            results(as.data.frame(data))
          }
          
          removeNotification("loading")
          showNotification("Success!", type = "message", duration = 3)
          
        }, error = function(e) {
          removeNotification("loading")
          showNotification(paste("Error:", e$message), type = "error", duration = 5)
          results(NULL)
        })
      }, ignoreInit = TRUE)
    })
  })
  
  # Output: has results flag
  output$has_results <- reactive({
    !is.null(results())
  })
  outputOptions(output, "has_results", suspendWhenHidden = FALSE)
  
  # Output: result title
  output$result_title <- renderText({
    paste("Results:", current_function())
  })
  
  # Output: execution info
  output$execution_info <- renderText({
    df <- results()
    if (!is.null(df)) {
      paste0("Returned ", nrow(df), " rows × ", ncol(df), " columns in ", execution_time(), " seconds")
    }
  })
  
  # Output: results table (DT version)
  output$results_table <- if(has_DT) {
    DT::renderDT({
      df <- results()
      if (!is.null(df)) {
        DT::datatable(
          df,
          options = list(
            pageLength = 10,
            scrollX = TRUE,
            dom = 'frtip'
          ),
          class = 'cell-border stripe hover',
          rownames = FALSE
        )
      }
    })
  } else {
    NULL
  }
  
  # Output: results table (simple version)
  output$results_table_simple <- renderTable({
    results()
  })
  
  # Download handler
  output$download_csv <- downloadHandler(
    filename = function() {
      paste0(gsub(" ", "_", current_function()), "_", Sys.Date(), ".csv")
    },
    content = function(file) {
      write.csv(results(), file, row.names = FALSE)
    }
  )
}

# Run the app
shinyApp(ui = ui, server = server)
