# **Predictive Optimization – What is it?**

Predictive Optimization is a Databricks feature that **automatically maintains Unity Catalog managed tables**.

Normally, a data engineer might manually execute:

```
OPTIMIZE insurance.silver.claims;

ANALYZE TABLE insurance.silver.claims
COMPUTE STATISTICS;

VACUUM insurance.silver.claims;
```

With Predictive Optimization, Databricks automatically decides **which tables need maintenance and when to perform it**.

It performs these operations:

| Operation       | Purpose                                                        |
| --------------- | -------------------------------------------------------------- |
| `OPTIMIZE`      | Compacts small files and maintains clustering where applicable |
| `ANALYZE`       | Collects statistics for query optimization                     |
| `VACUUM`        | Removes obsolete data files according to retention settings    |
| `REFRESH INDEX` | Maintains supported full-text search indexes                   |

Predictive Optimization does not automatically execute `ZORDER BY`.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn



### **Is Predictive Optimization enabled by default?**

**Yes, by default in supported Azure Databricks accounts**, subject to workspace configuration.

However, it only works on **Unity Catalog delta tables**, not on hive metastore delta tables.

It also requires a supported Premium workspace and region.

### **How to check whether it is enabled**

Execute the following SQL:

```
DESCRIBE TABLE EXTENDED insurance.silver.claims;
```

Look for the **Predictive Optimization** property.

To explicitly enable it for a table:

```
ALTER TABLE insurance.silver.claims
ENABLE PREDICTIVE OPTIMIZATION;
```

Or enable it for all eligible tables in a schema:

```
ALTER SCHEMA insurance.silver
ENABLE PREDICTIVE OPTIMIZATION;
```

You can also manage the account-level default using:

**Databricks Account Console → Settings → Feature enablement → Predictive optimization**

Remember that these settings support inheritance from account to catalog, schema and table.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn



### **Does Predictive Optimization run on the job cluster?**

**No.** This is an important interview distinction.

For example:

1. Your daily ETL job executes on a classic Jobs Compute cluster.
2. The job writes data to `insurance.silver.claims`.
3. Predictive Optimization evaluates whether the managed table requires maintenance.
4. When appropriate, Databricks runs maintenance using separate serverless compute.

It does not use your existing ETL job cluster.

**Cost consideration:** Predictive Optimization uses billable serverless jobs compute, so enabling it does not mean maintenance is free.&#x20;

----------------------------------------

## **Senior Data Engineer interview answer**

> Photon is Databricks' native vectorized query execution engine, built in C++. It accelerates SQL and PySpark workloads without requiring code changes. It is enabled by default on supported compute configurations.
>
> Predictive Optimization automatically maintains Unity Catalog managed tables through operations such as OPTIMIZE, ANALYZE and VACUUM.
>
> Unlike Photon, Predictive Optimization does not run inside the ETL job cluster. It operates separately using serverless compute.
>
> In production, I verify that Photon is enabled for my ETL workloads and that Predictive Optimization is enabled for eligible Unity Catalog managed tables.

----
