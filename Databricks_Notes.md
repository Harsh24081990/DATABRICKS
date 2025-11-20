### SQL Editor 
SQL Editor uses **SQL Warehouses** (BI-friendly)
- Optimized for BI + reporting.
- Handles concurrent users better than clusters.
- Better performance for pure SQL workloads.
- It runs on SQL Warehouses, which are a different compute layer. They run on the same cloud provider where your Databricks workspace is hosted. SQL Warehouses still consume cloud compute (Azure/AWS/GCP).
- SQL Warehouses are part of Databricks, but they run on the cloud provider’s compute — exactly like clusters.
### Notebooks
Notebooks uses **clusters**, which are optimized for data engineering + Spark, not BI.

---------
