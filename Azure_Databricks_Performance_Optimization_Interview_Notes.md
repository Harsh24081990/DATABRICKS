# Azure Databricks Performance Optimization — Senior Data Engineer Interview Notes

> **Scope:** Paid/production Azure Databricks, Delta Lake and Unity Catalog (UC). Examples use `main.silver.claims`, `main.gold.claims`, and `main.gold.claim_summary` as **illustrative table names**; replace them with real objects. SQL examples run in supported Databricks SQL/notebook contexts; PySpark examples run in Databricks notebooks/jobs. **Updated: December 2026.**

## 1. First understand: runtime vs. storage optimization

- **Runtime / code optimization:** Changes how Spark processes a query/job (tasks, partitions, joins, memory, execution plan). Usually does **not** permanently change the source table layout.
- **Storage / table optimization:** Changes how a table is physically organized or maintained, helping **future** reads. Applied at table creation, during writes, or in maintenance jobs.
- **Compute / managed optimization:** Provided by Databricks engine or automatic maintenance; often better than hand-tuning every notebook.

| Technique | Main category | Where applied | Main benefit | Current guidance |
|---|---|---|---|---|
| `cache()` / `CACHE TABLE` | Runtime | Reused queries/DataFrames | Avoid repeated computation | Selective; SQL cache on classic compute only |
| `persist()` | Runtime | Reused DataFrames | Cache with chosen storage level | Selective on classic compute |
| `repartition()` / SQL hint | Runtime | DataFrame/query plan | Redistribute work; address skew/parallelism | Only when measurements justify shuffle |
| `coalesce()` / SQL hint | Runtime | DataFrame/query plan | Reduce execution partitions cheaply | Selective; avoid one giant partition |
| `bucketBy()` / `CLUSTERED BY` | Storage, legacy | Non-Delta file-based tables | Hash buckets for some joins | **Avoid for new Delta tables** |
| `partitionBy()` / `PARTITIONED BY` | Storage | Table writes/creation | Directory-based partition pruning | Legacy/special cases; use liquid clustering for new Delta tables |
| `ZORDER BY` | Storage maintenance | `OPTIMIZE` on non-liquid Delta | File-level data skipping | Existing non-liquid Delta tables |
| `OPTIMIZE` | Storage maintenance | Delta table maintenance | Compact files; maintain clustering | Use predictive optimization when available |
| **Liquid Clustering** | Storage layout | Table creation/ALTER + OPTIMIZE | Flexible file skipping | **Preferred for new Delta tables** |
| Broadcast join | Runtime | Query join strategy | Avoid large-side shuffle | Strong selective optimization |
| AQE / auto shuffle | Runtime, adaptive | Query engine configuration | Adjust join/partition plan at runtime | **Usually keep enabled by default** |
| Photon | Compute/query engine | Supported compute settings | Faster SQL/Spark execution | **Prefer enabled where supported** |
| Optimized writes / auto compaction | Storage/write path | Automatic or legacy table settings | Reduce small files | **Prefer managed defaults** |
| Predictive Optimization + statistics | Automatic maintenance | UC managed tables | Maintain files and optimizer stats | **Prefer enabled** |
| Disk caching | Compute/read path | Databricks-managed | Faster repeated file reads | Prefer automatic over manual Spark caching |

## 2. Runtime techniques (used inside jobs/queries)

### 2.1 Caching — `cache()` / `CACHE TABLE`
**Definition:** Reuses an intermediate result so repeated actions avoid recomputing its transformations.

**Use when:** The **same expensive transformed DataFrame** is used several times in one job. Do not cache every DataFrame or a dataset read only once.

**PySpark (classic compute):**
```python
from pyspark.sql.functions import col

claims = spark.table("main.silver.claims").filter(col("claim_amount") > 0)
claims.cache()            # lazy on classic compute
claims.count()            # first action materializes it
# ... reuse claims in several actions ...
claims.unpersist()
```

**SQL (classic Databricks Runtime, not serverless):**
```sql
CACHE TABLE main.silver.claims;
-- Run repeated queries against this table.
UNCACHE TABLE main.silver.claims;
```

**Production caution:** Databricks recommends *automatic disk caching* over manually using Spark cache for repeated Parquet/Delta reads. `CACHE TABLE` is **unsupported on serverless**. DataFrame `cache()` on serverless is a **Public Preview** (supported environments only) and **eagerly** creates a session-local snapshot; it is not the same as classic cluster caching.

### 2.2 Persistence — `persist()`
**Definition:** Same reuse goal as `cache()`, but lets you choose a storage level (memory, disk, etc.) on classic Spark compute. `cache()` uses a default storage level.

**PySpark (classic compute):**
```python
from pyspark import StorageLevel

df = spark.table("main.silver.claims").filter("claim_amount > 0")
df.persist(StorageLevel.MEMORY_AND_DISK)
df.count()
# ... reuse df ...
df.unpersist()
```

**SQL equivalent (classic compute only):**
```sql
CACHE TABLE main.silver.claims
OPTIONS ('storageLevel' = 'MEMORY_AND_DISK');
UNCACHE TABLE main.silver.claims;
```

**Caution:** SQL has no separate `PERSIST TABLE` statement; `CACHE TABLE ... OPTIONS` is the closest equivalent. On **serverless** `df.persist(level)` may work in the caching preview but **ignores the requested storage level**.

### 2.3 Repartitioning — `repartition()`
**Definition:** Redistributes data into Spark **execution partitions**, generally with a full shuffle. Not the same as a stored Delta table partition.

**Use when:** Tasks are badly imbalanced, an expensive shuffle needs an appropriate level of parallelism, or a specific repartitioning key demonstrably helps.

**PySpark:**
```python
df = spark.table("main.silver.claims")
rebalanced = df.repartition(100, "policy_id")  # shuffle
```

**SQL:**
```sql
SELECT /*+ REPARTITION(100, policy_id) */ *
FROM main.silver.claims;
```

**Caution:** Extra shuffles can make jobs **slower**. Do not automatically insert `repartition(100)` before every write; optimized writes already tune many output files.

### 2.4 Coalescing — `coalesce()`
**Definition:** Reduces the number of **execution partitions**, usually without a full shuffle. Useful after a strong filter when too many small partitions remain.

**PySpark:**
```python
df = spark.table("main.silver.claims").filter("claim_status = 'APPROVED'")
smaller = df.coalesce(16)
```

**SQL:**
```sql
SELECT /*+ COALESCE(16) */ *
FROM main.silver.claims
WHERE claim_status = 'APPROVED';
```

**Caution:** `coalesce(1)` can create a serious bottleneck. SQL `COALESCE(x, y)` for null handling is **a different function**. Do not use coalesce/repartition solely to control Delta file counts when optimized writes manage them.

### 2.5 Broadcast join (additional important optimization)
**Definition:** Copies a **small** lookup/dimension table to executors so Spark can avoid shuffling the large fact table.

**PySpark:**
```python
from pyspark.sql.functions import broadcast

facts = spark.table("main.silver.claims")
dim = spark.table("main.silver.policies")   # only broadcast if actually small
joined = facts.join(broadcast(dim), "policy_id")
```

**SQL:**
```sql
SELECT /*+ BROADCAST(p) */ c.*, p.policy_type
FROM main.silver.claims c
JOIN main.silver.policies p ON c.policy_id = p.policy_id;
```

**Use when:** One side of a join is small enough to fit safely in executor memory. **Do not force** broadcasting a large table; AQE/optimizer may already select the right strategy.

### 2.6 Adaptive Query Execution (AQE) + auto-optimized shuffle
**Definition:** Databricks can re-optimize joins, skew handling and post-shuffle partition counts based on statistics observed **during execution**. **Enabled by default**.

**SQL (example: inspect or override only if needed):**
```sql
SET spark.databricks.optimizer.adaptive.enabled = true;
SET spark.sql.shuffle.partitions = auto;
```

**PySpark:**
```python
spark.conf.set("spark.databricks.optimizer.adaptive.enabled", "true")
spark.conf.set("spark.sql.shuffle.partitions", "auto")
```

**Guidance:** Leave defaults alone unless Spark UI / query profile identifies a problem. **Streaming note:** Do not change shuffle partition count across restarts using the same streaming checkpoint.

## 3. Storage and table techniques

### 3.1 Bucketing — legacy `bucketBy()`
**Definition:** Divides data into a fixed number of hash buckets by selected columns. Historically may reduce join cost for compatible bucketed tables.

**PySpark (non-Delta Parquet example):**
```python
(df.write.format("parquet")
   .mode("overwrite")
   .bucketBy(16, "policy_id")
   .saveAsTable("hive_metastore.default.bucketed_claims"))
```

**SQL (legacy, non-Delta table):**
```sql
CREATE TABLE hive_metastore.default.bucketed_claims (
  claim_id BIGINT, policy_id BIGINT, claim_amount DOUBLE
)
USING PARQUET
CLUSTERED BY (policy_id) INTO 16 BUCKETS;
```

**Warning:** Fixed `CLUSTERED BY ... INTO ... BUCKETS` is **not supported for Delta or Iceberg tables**. The SQL example is for **legacy/non-Delta setups**, not a recommended UC-managed Delta design. Bucket counts are rigid; don't confuse this with Delta `CLUSTER BY` (liquid clustering).

### 3.2 Partitioning — `partitionBy()` / `PARTITIONED BY`
**Definition:** Writes records to **separate directory partitions** by column values; queries can skip directories through *partition pruning*.

**PySpark:**
```python
(df.write.format("delta")
   .mode("overwrite")
   .partitionBy("claim_year")
   .saveAsTable("main.silver.claims_by_year"))
```

**SQL:**
```sql
CREATE TABLE main.silver.claims_by_year (
  claim_id BIGINT, claim_year INT, policy_id BIGINT, claim_amount DOUBLE
)
USING DELTA
PARTITIONED BY (claim_year);
```

**Use when:** Maintaining legacy tables or a proven specialized workload. Avoid excessively high-cardinality partition keys and small partitions. For **new Delta tables**, Databricks recommends liquid clustering rather than manual partitioning.

### 3.3 Z-Ordering — `ZORDER BY`
**Definition:** Reorders data across Delta files so related column values tend to be close together, improving **file-level data skipping**.

**SQL:**
```sql
OPTIMIZE main.silver.claims
ZORDER BY (policy_id);
```

**PySpark (Delta API):**
```python
from delta.tables import DeltaTable

DeltaTable.forName(spark, "main.silver.claims") \
    .optimize().executeZOrderBy("policy_id")
```

**Use when:** Existing **non-liquid** Delta tables frequently filter on `policy_id` or other useful high-cardinality columns. **Cannot combine** `ZORDER` with liquid clustering; it also cannot Z-Order on a physical partition column.

### 3.4 `OPTIMIZE` — compaction and layout maintenance
**Definition:** Rewrites small data files into better-sized files; on a liquid-clustered table it also incrementally organizes data by clustering keys.

**SQL:**
```sql
OPTIMIZE main.silver.claims;
-- On a liquid-clustered table after changing keys (DBR 16.0+):
OPTIMIZE main.silver.claims FULL;
```

**PySpark (Delta API):**
```python
from delta.tables import DeltaTable
DeltaTable.forName(spark, "main.silver.claims") \
    .optimize().executeCompaction()

# Full reclustering: run SQL from PySpark (not a DeltaTable builder method)
spark.sql("OPTIMIZE main.silver.claims FULL")
```

**Difference:** `OPTIMIZE` is a **maintenance command**, not another competing partition-layout strategy. It can compact normal Delta tables or implement **liquid clustering / ZORDER** as appropriate. `OPTIMIZE FULL` is a **forced reclustering operation**, not a separate kind of clustering. Enable UC predictive optimization to avoid duplicate scheduled maintenance where possible.

### 3.5 Liquid Clustering — preferred Delta table layout
**Definition:** Flexibly co-locates records using clustering keys for efficient file skipping, without rigid directories or bucket counts.

**SQL — create new table with manual keys:**
```sql
CREATE TABLE main.gold.claims (
  claim_id BIGINT, policy_id BIGINT, claim_status STRING, claim_amount DOUBLE
)
USING DELTA
CLUSTER BY (policy_id);
```

**SQL — automatic key selection (UC managed table):**
```sql
CREATE TABLE main.gold.claims_auto (
  claim_id BIGINT, policy_id BIGINT, claim_status STRING, claim_amount DOUBLE
)
USING DELTA
CLUSTER BY AUTO;
```

**PySpark — new table with manual keys:**
```python
df = spark.table("main.silver.claims")
(df.write.format("delta")
   .clusterBy("policy_id")
   .saveAsTable("main.gold.claims_clustered"))
```

**PySpark — automatic keys (supported Databricks Runtime):**
```python
(df.write.format("delta")
   .option("clusterByAuto", "true")
   .saveAsTable("main.gold.claims_auto_df"))
```

**Existing unpartitioned Delta table / change keys:**
```sql
ALTER TABLE main.gold.claims CLUSTER BY (claim_status);
OPTIMIZE main.gold.claims FULL;  -- recluster historical files as needed
```

**Existing partitioned Delta table (DBR 18.1+):**
```sql
ALTER TABLE main.silver.legacy_claims
REPLACE PARTITIONED BY WITH CLUSTER BY (claim_year);
```

**Important:** `CLUSTER BY AUTO` needs supported UC-managed Delta and related automatic management. Automatic clustering also supports **Lakeflow streaming tables and materialized views**; define their clustering in the **pipeline definition**, not by arbitrarily altering those pipeline-managed tables. Liquid clustering **cannot** be combined with `PARTITIONED BY` or `ZORDER BY` on the same table. `OPTIMIZE FULL` requires DBR 16.0+.

### 3.6 Optimized writes + auto compaction (additional)
**Definition:** Optimized writes choose better-sized output files **during a write**; auto compaction merges small files **after writes**. They reduce the small-file problem but do not replace all `OPTIMIZE` needs.

**SQL / PySpark:** On modern **Unity Catalog managed tables**, prefer the **built-in automatic defaults**—there is often **no manual statement required**. For an older/external Delta workload, administrators may use table properties:
```sql
ALTER TABLE main.silver.legacy_claims SET TBLPROPERTIES (
  'delta.autoOptimize.optimizeWrite' = 'true',
  'delta.autoOptimize.autoCompact' = 'auto'
);
```
```python
# Same table-level configuration from a PySpark notebook:
spark.sql("""ALTER TABLE main.silver.legacy_claims SET TBLPROPERTIES
 ('delta.autoOptimize.optimizeWrite'='true',
  'delta.autoOptimize.autoCompact'='auto')""")
```
**Guidance:** Avoid blindly setting these on modern managed tables, where Databricks already tunes file sizes. Avoid `coalesce(1)` before output writes.

### 3.7 Predictive Optimization + table statistics (additional)
**Definition:** UC-managed-table maintenance automatically runs **OPTIMIZE, VACUUM and ANALYZE** when useful. Table statistics help the optimizer choose efficient plans.

**SQL:**
```sql
ALTER TABLE main.gold.claims ENABLE PREDICTIVE OPTIMIZATION;
ANALYZE TABLE main.gold.claims COMPUTE STATISTICS;
-- Also useful when appropriate:
ANALYZE TABLE main.gold.claims COMPUTE STATISTICS FOR ALL COLUMNS;
```

**PySpark:**
```python
spark.sql("ALTER TABLE main.gold.claims ENABLE PREDICTIVE OPTIMIZATION")
spark.sql("ANALYZE TABLE main.gold.claims COMPUTE STATISTICS")
```

**Guidance:** Predictive optimization is often **enabled by default** or inherited; check its effective state before changing settings. Prefer it to manual recurring `OPTIMIZE` and `ANALYZE` on UC-managed tables. `VACUUM` **deletes obsolete files** for storage cleanup; it is **not** the same as `OPTIMIZE` and can affect time travel retention.

## 4. Compute and read optimizations

### 4.1 Photon (additional)
**Definition:** Databricks' vectorized execution engine that accelerates compatible SQL, DataFrame and Delta workloads.

- **Where:** Enable Photon on supported SQL warehouses / Databricks jobs or compute settings; **not** `df.photon()` in PySpark and not a per-query SQL function.
- **SQL example:** `SELECT policy_id, SUM(claim_amount) FROM main.silver.claims GROUP BY policy_id;`
- **PySpark equivalent:** `spark.table("main.silver.claims").groupBy("policy_id").sum("claim_amount")`
- Both may benefit when run on **Photon-enabled compute**. Check query profile for actual execution rather than assuming every operation is Photon accelerated.

### 4.2 Automatic disk cache (additional)
**Definition:** Databricks can automatically store remote Delta/Parquet file data on worker-local SSDs to speed up repeated reads.

- **Where:** Compute infrastructure/read path; not a `cache()` call on a DataFrame.
- **SQL:** `SELECT * FROM main.silver.claims WHERE policy_id = 501;`
- **PySpark:** `spark.table("main.silver.claims").filter("policy_id = 501").count()`
- These can benefit **automatically** on supported compute. No separate SQL or PySpark syntax is needed to trigger disk caching; serverless caching behavior differs by feature.

## 5. How to decide: which technique is best?

**There is no single best technique for every workload.** For **new, production Delta tables on paid Azure Databricks**, start with:

1. **UC-managed Delta + automatic liquid clustering (`CLUSTER BY AUTO`)** where available and suitable; otherwise pick a few query-driven keys with `CLUSTER BY (...)`.
2. **Predictive Optimization** for automatic file maintenance and table statistics; avoid duplicate manual maintenance jobs.
3. **Photon + AQE** on supported compute; let default join/shuffle optimizations work before hard-coding hints.
4. **Query tuning:** filter early, avoid unnecessary columns, use built-in Spark SQL functions, and selectively **broadcast truly small dimensions**.
5. **Use `repartition`, `coalesce`, and Spark caching only when a measured bottleneck justifies them**. Avoid bucketing for new Delta tables.

| Symptom | Investigate first | Consider |
|---|---|---|
| Many tiny Delta files; slow scans | File counts, maintenance history | Predictive optimization, `OPTIMIZE` |
| Query filters scan lots of irrelevant data | Query profile, data-skipping columns | Liquid clustering keys, statistics |
| Skewed joins / slow shuffle tasks | Spark UI stages and task skew | AQE, broadcast small dimension, selective repartition |
| Same expensive intermediate recomputed repeatedly | Stage lineage / plan | Cache or persist (with compute-specific limitations) |
| Too many tasks after filtering | Execution partitions | Selective `coalesce()` |
| Slow writes / tiny outputs | Write plan and file sizes | Optimized writes/defaults, not `coalesce(1)` |
| BI Gold query slow | Query profile, warehouse config | Photon SQL warehouse, clustering, statistics, materialized views |

## 6. What belongs in Bronze, Silver, and Gold?

| Medallion layer | Main workload | Highest-value optimizations | Use with care / usually avoid |
|---|---|---|---|
| **Bronze** | High-volume incremental ingestion; raw append | Auto Loader/streaming correctness, appropriate file sizes, UC defaults; liquid clustering **if measured filters benefit** | Over-clustering low-value raw data, manual caching, excessive partition directories |
| **Silver** | Cleansing, joins, dedup, CDC, MERGE | **AQE**, selective broadcast join, Photon, **liquid clustering** on common join/filter/MERGE predicates, Predictive Optimization, healthy file sizes | Forced repartition everywhere, over-caching, unnecessary repeated `OPTIMIZE` |
| **Gold** | Aggregations, dashboards, serving queries | **Liquid clustering (often AUTO)** on high-value filters, Photon SQL warehouses, Predictive Optimization/statistics, materialized views / pre-aggregations | Bucketing; traditional partitioning + ZORDER for newly designed Delta tables |

**Practical example:** Bronze lands claim events; Silver joins claims to a *small* policy lookup and runs MERGE on `claim_id`; Gold aggregates approved claims by `claim_status` and date. **Silver** may benefit from broadcast + AQE + clustering keyed to selective MERGE/filter access. **Gold** may benefit most from a materialized summary, Photon warehouse and clustering chosen from actual dashboard filters. Cluster keys should be validated from real query patterns, not selected solely because a column is used in a `GROUP BY`.

## 7. Critical interview distinctions (one-liners)

- **`repartition()` vs `partitionBy()`:** shuffle/redistribute **execution tasks** vs physically organize **stored table directories**.
- **`coalesce()` vs `OPTIMIZE`:** reduce the number of **Spark execution partitions** vs compact/cluster **persisted Delta files**.
- **`bucketBy()` vs liquid `CLUSTER BY`:** fixed hash buckets on **non-Delta** tables vs flexible, managed **Delta layout**.
- **`ZORDER` vs liquid clustering:** older layout operation on non-liquid Delta vs preferred flexible clustering; **not combinable**.
- **`OPTIMIZE` vs liquid clustering:** `OPTIMIZE` is a **maintenance command**; liquid clustering defines **how table data should be organized**.
- **Cache vs persist:** both reuse computations; persist selects a storage level on classic compute.
- **Classic vs serverless caching:** `CACHE TABLE` unsupported on serverless; DataFrame cache/persist on serverless is **preview** and has different semantics.
- **Runtime vs storage:** runtime tuning affects **this execution**; table layout/maintenance helps **future queries**, too.

### Interview-ready answer

> In Azure Databricks, I separate optimization into **runtime execution**, **storage layout**, and **managed compute/maintenance**. Repartition, coalesce, caching, broadcast joins and AQE affect how Spark executes a job. PartitionBy, legacy bucketing, ZORDER and liquid clustering affect how table files are laid out. OPTIMIZE compacts/reclusters table files. For new Unity Catalog Delta tables, I prefer **liquid clustering**, **predictive optimization**, **Photon** and **AQE**, then apply manual repartitioning, caching or join hints only if execution metrics identify a real bottleneck. Silver is typically join/CDC-heavy; Gold is read/reporting-heavy, so I tune each layer for its workload.

## 8. Official references (Azure Databricks)

- [Optimization recommendations](https://learn.microsoft.com/en-us/azure/databricks/optimizations/)
- [Liquid clustering](https://learn.microsoft.com/en-us/azure/databricks/delta/clustering)
- [Automatic liquid clustering](https://learn.microsoft.com/en-us/azure/databricks/tables/automatic-liquid-clustering)
- [OPTIMIZE and file layout](https://learn.microsoft.com/en-us/azure/databricks/delta/optimize)
- [ZORDER and data skipping](https://learn.microsoft.com/en-us/azure/databricks/delta/data-skipping)
- [AQE](https://learn.microsoft.com/en-us/azure/databricks/optimizations/aqe)
- [SQL partition/join hints](https://learn.microsoft.com/en-us/azure/databricks/sql/language-manual/sql-ref-syntax-qry-select-hints)
- [CACHE TABLE guidance](https://learn.microsoft.com/en-us/azure/databricks/sql/language-manual/sql-ref-syntax-aux-cache-cache-table)
- [Serverless DataFrame caching (preview)](https://learn.microsoft.com/en-us/azure/databricks/compute/serverless/dataframe-cache)
- [Optimized writes and auto compaction](https://learn.microsoft.com/en-us/azure/databricks/optimizations/auto-optimize)
- [Predictive optimization](https://learn.microsoft.com/en-us/azure/databricks/optimizations/predictive-optimization)
- [CREATE TABLE SQL: bucketing vs Delta clustering](https://learn.microsoft.com/en-us/azure/databricks/sql/language-manual/sql-ref-syntax-ddl-create-table-using)

---
*Note:* Examples are teaching templates, **not tested against your actual workspace**. Check table permissions, compute type, Delta protocol/runtime compatibility and actual execution metrics before applying them in production.
