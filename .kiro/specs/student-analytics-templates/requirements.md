# Requirements Document

## Introduction

This feature enables college students to easily add their own analytics queries to the Data Lake Analytics Workshop by providing simplified templates and clear documentation. Students should only need to write the core analysis logic while the framework handles all boilerplate code, AWS integration, and deployment automation.

## Glossary

- **Analytics_Template**: A pre-configured code structure that handles AWS Lambda integration, S3 data loading, logging, and result formatting, allowing students to focus only on writing analysis logic
- **Lambda_Factory**: The Terraform module that automatically discovers analytics scripts and creates corresponding containerized Lambda functions
- **Student_Script**: A Python or R file created by a student that contains only the analysis logic function
- **Handler_Framework**: The wrapper code that provides the `handler_context` object with methods for data access, logging, and result saving
- **GitHub_Action**: The automated workflow that builds and deploys new analytics functions when code is pushed

## Requirements

### Requirement 1: Simplified Python Template

**User Story:** As a college student, I want a simple Python template where I only write my analysis function, so that I can focus on learning data analytics without worrying about AWS infrastructure.

#### Acceptance Criteria

1. THE Analytics_Template SHALL provide a Python template file with a single `analyze(df)` function signature that receives a Polars DataFrame
2. WHEN a student creates a new Python script following the template, THE Lambda_Factory SHALL automatically discover and deploy it as a Lambda function
3. THE Analytics_Template SHALL include inline comments explaining each section and what the student should modify
4. THE Analytics_Template SHALL handle all S3 data loading, error handling, and result formatting automatically
5. WHEN the student's `analyze()` function returns a Polars DataFrame, THE Handler_Framework SHALL automatically format it as JSON for the API response

### Requirement 2: Simplified R Template

**User Story:** As a college student, I want a simple R template where I only write my analysis function, so that I can learn R data analytics in a real cloud environment.

#### Acceptance Criteria

1. THE Analytics_Template SHALL provide an R template file with a single `analyze(df)` function signature that receives a data.frame
2. WHEN a student creates a new R script following the template, THE Lambda_Factory SHALL automatically discover and deploy it as a Lambda function
3. THE Analytics_Template SHALL include inline comments explaining each section and what the student should modify
4. THE Analytics_Template SHALL handle all S3 data loading, error handling, and result formatting automatically
5. WHEN the student's `analyze()` function returns a data.frame, THE Handler_Framework SHALL automatically format it as JSON for the API response

### Requirement 3: Automatic Function Discovery and Deployment

**User Story:** As a college student, I want my new analytics script to be automatically deployed when I push to GitHub, so that I don't need to learn Terraform or AWS deployment.

#### Acceptance Criteria

1. WHEN a student adds a new `.py` file to `analytics/python/`, THE Lambda_Factory SHALL automatically create a new Lambda function for it
2. WHEN a student adds a new `.R` file to `analytics/r/`, THE Lambda_Factory SHALL automatically create a new Lambda function for it
3. WHEN code is pushed to the main branch, THE GitHub_Action SHALL automatically build Docker images and deploy updated functions
4. THE GitHub_Action SHALL provide clear error messages if a student's script has syntax errors or missing dependencies
5. WHEN deployment completes, THE GitHub_Action SHALL output the function URL so students can test their analysis

### Requirement 4: Student Documentation

**User Story:** As a college student, I want clear step-by-step documentation on how to add my own analytics query, so that I can successfully complete the workshop assignment.

#### Acceptance Criteria

1. THE Documentation SHALL include a "Quick Start" section with numbered steps to create a new analytics function
2. THE Documentation SHALL include example queries for common analytics patterns (aggregation, filtering, joins)
3. THE Documentation SHALL explain the available data columns and their types in the sample dataset
4. THE Documentation SHALL include troubleshooting guidance for common errors
5. THE Documentation SHALL explain how to test functions locally before deploying

### Requirement 5: Input Parameter Support

**User Story:** As a college student, I want to pass parameters to my analytics function, so that I can create flexible queries that filter or customize the analysis.

#### Acceptance Criteria

1. THE Handler_Framework SHALL pass event parameters to the student's `analyze()` function as a second argument
2. THE Analytics_Template SHALL demonstrate how to access and use input parameters
3. WHEN a student's function receives invalid parameters, THE Handler_Framework SHALL return a helpful error message
4. THE Documentation SHALL include examples of parameterized queries

### Requirement 6: Local Testing Support

**User Story:** As a college student, I want to test my analytics function locally before deploying, so that I can iterate quickly and debug issues.

#### Acceptance Criteria

1. THE Analytics_Template SHALL include a `if __name__ == "__main__"` block for local testing in Python
2. THE Analytics_Template SHALL include a local testing section for R scripts
3. THE Local_Testing_Framework SHALL generate sample data matching the production schema
4. WHEN running locally, THE Handler_Framework SHALL simulate the Lambda context with mock S3 data
