# Pure R Lambda Container using Rocker base image
FROM rocker/r-base:4.3.2

# Build arguments
ARG SCRIPT_NAME
ARG SOURCE_PATH

# Install system dependencies for Lambda and R packages
RUN apt-get update && \
    apt-get install -y \
        curl \
        ca-certificates \
        libcurl4-openssl-dev \
        libssl-dev \
        libxml2-dev \
        jq && \
    rm -rf /var/lib/apt/lists/*

# Install required R packages
RUN R -e "install.packages(c('jsonlite', 'dplyr', 'lubridate', 'httr'), repos='https://cran.rstudio.com/')"

# Set up Lambda environment directories
ENV LAMBDA_TASK_ROOT=/var/task
ENV LAMBDA_RUNTIME_DIR=/var/runtime
RUN mkdir -p ${LAMBDA_TASK_ROOT} ${LAMBDA_RUNTIME_DIR}

# Copy the analytics script
COPY ${SOURCE_PATH} ${LAMBDA_TASK_ROOT}/analytics_script.R

# Copy utility modules
COPY terraform/modules/lambda-factory/dockerfiles/utils/ ${LAMBDA_TASK_ROOT}/utils/

# Copy the R Lambda handler
COPY terraform/modules/lambda-factory/dockerfiles/lambda_handler.R ${LAMBDA_TASK_ROOT}/

# Copy and set up the bootstrap script
COPY terraform/modules/lambda-factory/dockerfiles/bootstrap ${LAMBDA_RUNTIME_DIR}/
RUN chmod +x ${LAMBDA_RUNTIME_DIR}/bootstrap

# Set working directory
WORKDIR ${LAMBDA_TASK_ROOT}

# Set the entrypoint
ENTRYPOINT ["/var/runtime/bootstrap"]