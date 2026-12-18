- https://learn.microsoft.com/en-us/azure/databricks/tables/clustering

### NOTE:
- repartition() → Runtime optimization (during Spark job execution).
- partitionBy() → Storage-level optimization (applied when writing data).
- Liquid Clustering → Storage-level optimization (configured on a Delta table and maintained during writes/optimization).

  ====================================
- Liquid Clustering is a Delta Lake optimization feature, not a native Apache Spark feature. It is available in both Azure Databricks and open-source Delta Lake.
However, Databricks provides additional managed capabilities such as Automatic Liquid Clustering and Predictive Optimization, which are not available in standalone Spark with open-source Delta Lake.
- ========================================


