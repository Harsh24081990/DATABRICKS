In **Azure Databricks (paid/enterprise version)**, both **Photon** and **Predictive Optimization** improve performance, but they work at different levels.

- **Photon → Runtime optimization:** Makes SQL and PySpark jobs execute faster.
- **Predictive Optimization → Storage/table maintenance:** Automatically optimizes Delta tables to improve future queries.

-----
# **Photon – What is it?**

Photon is a **high-performance query execution engine developed by Databricks in C++**.

Apache Spark normally executes SQL and DataFrame operations using its JVM-based execution engine.

Photon replaces supported parts of that execution with a native, vectorized engine that processes batches of rows efficiently.

### **Example**

Suppose your Silver table contains 100 million insurance claim records.

```
df = spark.read.table("insurance.silver.claims")result = (    df.groupBy("policy_id")      .sum("claim_amount"))display(result)
```

**Without Photon:** Spark executes the aggregation using its standard execution engine.

**With Photon:** Supported operations can execute through Photon, improving CPU efficiency and potentially reducing execution time.

You do not need to rewrite your PySpark or SQL code.

### **Is Photon enabled by default in a job cluster?**

| Compute type                     | Photon default        |
| -------------------------------- | --------------------- |
| Classic All-Purpose Compute (UI) | Enabled               |
| Classic Jobs Compute (UI)        | Enabled               |
| Serverless Jobs                  | Automatically enabled |
| SQL Warehouses                   | Enabled               |
| Serverless Lakeflow Pipelines    | Enabled               |

For classic Jobs Compute, check:

**Workspace → Jobs & Pipelines → Your Job → Compute → Edit → Performance → Use Photon Acceleration**

For jobs created through the Jobs API, Terraform or other automated configuration, verify that Photon is explicitly configured.

Example Jobs API compute configuration:

```
{
  "runtime_engine": "PHOTON"
}
```

Photon may fall back to standard Spark execution for unsupported operations, such as Python UDFs and RDD-based code.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1

----------------------

