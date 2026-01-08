# Implementation Plan: Student Analytics Templates

## Overview

This implementation creates a simplified template system for college students to add their own analytics queries. The approach prioritizes minimal boilerplate - students write only an `analyze(df, params)` function while the framework handles everything else.

## Tasks

- [x] 1. Create Python student template
  - [x] 1.1 Create `analytics/python/_template.py` with simplified `analyze(df, params)` signature
    - Include comprehensive inline comments explaining each section
    - Provide example analysis code (group by, aggregation)
    - Include local testing block with sample data generation
    - _Requirements: 1.1, 1.3, 6.1_
  - [x] 1.2 Update Python handler to support new `analyze()` function signature
    - Detect if script has `analyze()` vs legacy `handler()` function
    - Auto-load S3 data and pass to `analyze()`
    - Extract params from event body
    - _Requirements: 1.4, 1.5, 5.1_

- [x] 2. Create R student template
  - [x] 2.1 Create `analytics/r/_template.R` with simplified `analyze(df, params)` signature
    - Include comprehensive inline comments explaining each section
    - Provide example analysis code using dplyr
    - Include local testing function with sample data generation
    - _Requirements: 2.1, 2.3, 6.2_
  - [x] 2.2 Update R handler to support new `analyze()` function signature
    - Detect if script has `analyze()` vs legacy `handler()` function
    - Auto-load S3 data and pass to `analyze()`
    - Extract params from event body
    - _Requirements: 2.4, 2.5, 5.1_

- [x] 3. Create student documentation
  - [x] 3.1 Create `docs/STUDENT_GUIDE.md` with step-by-step instructions
    - Quick Start section with numbered steps
    - Data schema documentation with column types
    - Example queries for common patterns
    - Parameter usage examples
    - Troubleshooting section
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 5.2, 5.4_
  - [x] 3.2 Update `analytics/README.md` with overview and links
    - Brief explanation of the template system
    - Links to templates and full guide
    - _Requirements: 4.1_

- [x] 4. Update GitHub Actions for student workflow
  - [x] 4.1 Add function URL output to deployment workflow
    - Output deployed function URLs in workflow summary
    - Make URLs easily copyable for students
    - _Requirements: 3.3, 3.5_
  - [x] 4.2 Add syntax validation step for student scripts
    - Validate Python syntax before Docker build
    - Validate R syntax before Docker build
    - Provide clear error messages with line numbers
    - _Requirements: 3.4_

- [x] 5. Checkpoint - Verify templates work
  - Test Python template locally
  - Test R template locally
  - Ensure existing functions still work
  - Ensure all tests pass, ask the user if questions arise.

- [x] 6. Create example student functions
  - [x] 6.1 Create `analytics/python/category_summary.py` as a simple example
    - Use the new `analyze()` signature
    - Demonstrate parameter usage
    - Keep code minimal and educational
    - _Requirements: 1.2, 5.2_
  - [x] 6.2 Create `analytics/r/regional_summary.R` as a simple example
    - Use the new `analyze()` signature
    - Demonstrate parameter usage
    - Keep code minimal and educational
    - _Requirements: 2.2, 5.2_

- [x] 7. Deploy and verify
  - [x] 7.1 Run Terraform to deploy new functions
    - Verify Lambda Factory discovers new templates
    - Verify function URLs are generated
    - _Requirements: 3.1, 3.2_
  - [x] 7.2 Test deployed functions via URLs
    - Test Python example function
    - Test R example function
    - Verify parameter passing works
    - _Requirements: 5.1, 5.3_

- [x] 8. Final checkpoint
  - Ensure all tests pass, ask the user if questions arise.
  - Verify documentation is complete and accurate

## Notes

- Templates use `_template` prefix so they're not deployed as functions
- Existing `handler()` functions continue to work (backward compatible)
- Students only need to modify the `analyze()` function body
- Local testing uses generated sample data matching production schema
