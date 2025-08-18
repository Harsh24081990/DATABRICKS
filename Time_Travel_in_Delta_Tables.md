Yes, you can rollback a more than a year old **Delta table** in Databricks, but with conditions:

* Delta tables support **Time Travel** using `VERSION AS OF` or `TIMESTAMP AS OF`.
* By default, the retention period is **30 or 90 days** (configurable up to **365 days** max).
* If the retention was set properly (and old files weren’t vacuumed), you can query or restore data from a year ago.
* If the data files from one year back are already removed by **VACUUM** or retention settings, rollback is **not possible**.

✅ So: rollback to one year older is only possible **if retention was configured ≥ 365 days and VACUUM didn’t delete old files**.

-----

## You can change **retention period** in **two ways**:
## `logRetentionDuration`

---

### **1. Table-Level (Recommended)** 👉 Applies **only to that table**. More fine-grained control.

Using `ALTER TABLE` (what I showed earlier):

```sql
ALTER TABLE my_delta_table
SET TBLPROPERTIES (
  delta.logRetentionDuration = '365 days',
  delta.deletedFileRetentionDuration = '365 days'
);
```

### **2. Spark Session/Cluster Level** 👉 Applies **globally** for the session/cluster unless table overrides are set.

You can also set via Spark conf (applies to all Delta tables written in that session/cluster unless overridden):

```python
spark.conf.set("spark.databricks.delta.retentionDurationCheck.enabled", "false")  # optional, disables 7-day safety check
spark.conf.set("spark.databricks.delta.logRetentionDuration", "365 days")
spark.conf.set("spark.databricks.delta.deletedFileRetentionDuration", "365 days")
```
---

✅ In practice:

* For **specific tables** → use `ALTER TABLE`.
* For **all tables in a job/cluster** → use Spark conf.

-----

## commands to restore:-

- **describe history <table_name>** ---> gives the complete history of table in form of version numbers. (every update is captured in one version)
```
-- Query table as it was on a given date
SELECT * 
FROM my_delta_table TIMESTAMP AS OF '2024-08-18 00:00:00';

-- Query table as it was at version 50
SELECT * 
FROM my_delta_table VERSION AS OF 50;
```

- **Rollback (permanent rollback)**

```
RESTORE TABLE my_delta_table TO VERSION AS OF 50;
-- or
RESTORE TABLE my_delta_table TO TIMESTAMP AS OF '2024-08-18 00:00:00';

```

