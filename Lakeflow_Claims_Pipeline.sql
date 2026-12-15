-- Lakeflow Spark Declarative Pipelines - SQL source file
-- Run this as a source file inside a Lakeflow ETL pipeline.
-- Configure default catalog = main and schema = insurance_demo.
-- Prerequisite: JSON files under /Volumes/main/insurance_demo/landing/claims/
-- Outside the pipeline, create schema and volume if needed:
-- CREATE SCHEMA IF NOT EXISTS main.insurance_demo;
-- CREATE VOLUME IF NOT EXISTS main.insurance_demo.landing;

-- BRONZE: incrementally ingest new JSON files using Auto Loader.
CREATE OR REFRESH STREAMING TABLE bronze_claims
COMMENT 'Raw insurance claims ingested with Auto Loader'
TBLPROPERTIES ('quality' = 'bronze')
AS
SELECT *
FROM STREAM read_files(
  '/Volumes/main/insurance_demo/landing/claims/',
  format => 'json',
  schema => 'claim_id STRING, policy_id STRING, claim_amount STRING, claim_status STRING, claim_date STRING'
);

-- SILVER: enforce data quality; keep invalid raw rows in Bronze only.
CREATE OR REFRESH STREAMING TABLE silver_claims (
  CONSTRAINT valid_claim_id
    EXPECT (claim_id IS NOT NULL)
    ON VIOLATION DROP ROW,
  CONSTRAINT non_negative_amount
    EXPECT (claim_amount IS NOT NULL AND claim_amount >= 0)
    ON VIOLATION DROP ROW
)
COMMENT 'Clean and validated insurance claims'
TBLPROPERTIES ('quality' = 'silver')
AS
SELECT
  TRY_CAST(claim_id AS BIGINT) AS claim_id,
  TRY_CAST(policy_id AS BIGINT) AS policy_id,
  TRY_CAST(claim_amount AS DECIMAL(18, 2)) AS claim_amount,
  UPPER(TRIM(claim_status)) AS claim_status,
  TRY_CAST(claim_date AS DATE) AS claim_date
FROM STREAM bronze_claims;

-- GOLD: materialized aggregate; do not use STREAM in this SELECT.
CREATE OR REFRESH MATERIALIZED VIEW gold_claims_by_status
COMMENT 'Summary of claim count and amount by status'
TBLPROPERTIES ('quality' = 'gold')
AS
SELECT
  claim_status,
  COUNT(*) AS total_claims,
  SUM(claim_amount) AS total_claim_amount
FROM silver_claims
GROUP BY claim_status;
