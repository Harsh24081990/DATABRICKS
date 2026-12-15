# Lakeflow Spark Declarative Pipelines (formerly Delta Live Tables) — Azure Databricks

> **Senior Data Engineer interview notes | Azure Databricks paid/production environment**  
> Updated: **December 2026**  
> Companion SQL source: [`Lakeflow_Claims_Pipeline.sql`](./Lakeflow_Claims_Pipeline.sql)

---

## 1. What is Lakeflow Spark Declarative Pipelines?

**Lakeflow Spark Declarative Pipelines** (often called **Lakeflow pipelines**) is the modern name and development approach for the functionality previously called **Delta Live Tables (DLT)** in Azure Databricks.

It is a managed framework for building **batch and streaming ETL pipelines** in **SQL or Python**. You declare **which datasets to create and how they are derived**; Databricks analyzes those definitions, builds the dependency graph, and manages their execution, state, and monitoring.

**One-line interview answer:** *Lakeflow pipelines let us define Bronze, Silver, and Gold datasets declaratively, with managed dependencies, incremental ingestion, data-quality expectations, and CDC/SCD support.*

> **Naming clarification:** Databricks calls its managed offering *Lakeflow pipelines*; it builds upon *Apache Spark Declarative Pipelines (SDP)* and adds Databricks-specific production features such as Expectations and AUTO CDC.

## 2. Nine major features (similar to the older DLT notes)

1. **Declarative development:** Write SQL `CREATE OR REFRESH ...` statements or Python `@dp...` definitions; the pipeline resolves dataset dependencies.
2. **Data-quality Expectations:** Warn, drop invalid rows, or fail an update when records break defined rules.
3. **Incremental ingestion:** Process newly arriving files with **Auto Loader** and streaming tables; use CDC flows for source inserts/updates/deletes.
4. **Managed dependencies:** The pipeline determines that Bronze feeds Silver, and Silver feeds Gold; you don't manually order notebook executions for these dataset dependencies.
5. **Monitoring and lineage:** Inspect the pipeline graph, update status, event logs, and applicable data-quality metrics.
6. **Reliability:** Streaming state and checkpoint management, managed recovery, and Delta Lake's transactional guarantees.
7. **Delta Lake + Unity Catalog:** Pipeline outputs are backed by Delta tables, with catalog-based governance and discoverability.
8. **Triggered or continuous operation:** Run when scheduled/on demand or keep the pipeline processing continuously where appropriate.
9. **CDC and SCD handling:** `AUTO CDC` supports Type 1 (latest state) and Type 2 (history), with applicable pipeline compute/edition requirements.

**Remember:** Lakeflow pipelines manage **data transformations and the dataflow graph**. They are not a direct replacement for **ADF** or **Lakeflow Jobs**, which can orchestrate activities beyond the pipeline.

---

## 3. Three key dataset types

| Dataset type | What it does | Typical use |
| --- | --- | --- |
| **Streaming table** | Incrementally processes new source records through streaming reads; suited to append-only inputs | Bronze ingestion and straightforward streaming Silver |
| **Materialized view** | Stores precomputed query results; refresh may be incremental when the query supports it | Gold summaries and analytical joins |
| **Temporary / private view** | Organizes intermediate logic within the pipeline | Reusable transformations that do not need a published table |

**SQL keywords**

```sql
-- Incremental streaming dataset:
CREATE OR REFRESH STREAMING TABLE bronze_claims AS
SELECT * FROM STREAM read_files('/path/to/files', format => 'json');

-- Precomputed analytical result:
CREATE OR REFRESH MATERIALIZED VIEW gold_claims AS
SELECT claim_status, COUNT(*) AS total_claims
FROM silver_claims
GROUP BY claim_status;
```

- `STREAM` indicates **streaming read semantics**. Avoid it in materialized-view queries.
- Streaming tables generally expect **append-only** upstream data. For source updates/deletes, design for CDC instead of assuming streaming reads can apply changes automatically.
- A materialized view **is not the same as an ordinary SQL view**: its results are materialized and refreshed, but a full recomputation may be needed depending on the query and changes.

---

## 4. Practical scenario: insurance claims (ADLS → Bronze → Silver → Gold)

Suppose your company receives new insurance-claim JSON files in **ADLS Gen2**.

```text
ADLS Gen2 (governed through a Unity Catalog volume)
          |
          v  Auto Loader / STREAM read_files
bronze_claims  [Streaming Table: raw incoming claims]
          |
          v  Type conversions + Expectations
silver_claims  [Streaming Table: validated claims]
          |
          v  SQL aggregation / refresh
 gold_claims_by_status  [Materialized View]
```

**Sample claim record (one JSON object per line):**

```json
{"claim_id":"101","policy_id":"501","claim_amount":"20000.00","claim_status":"approved","claim_date":"2026-12-01"}
```

### 4.1. Prerequisites — run once, **outside** the pipeline

You need:

- A paid **Azure Databricks** workspace with **Unity Catalog**, permissions to run pipelines, and access to the source files.
- A catalog and schema to publish tables. Examples below use `main.insurance_demo`; **replace `main` if your workspace uses a different catalog**.
- A **Unity Catalog volume** for landing files. The example uses a managed volume named `landing`. For a production ADLS landing zone, an **external volume** may be more suitable.

Run these setup commands in a regular Databricks **SQL editor** or SQL notebook, using suitable permissions:

```sql
CREATE SCHEMA IF NOT EXISTS main.insurance_demo;
CREATE VOLUME IF NOT EXISTS main.insurance_demo.landing;
```

Upload one or more newline-delimited JSON files into the following volume directory (creating the `claims/` subfolder if needed):

```text
/Volumes/main/insurance_demo/landing/claims/
```

> A volume path represents a governed storage location; it is **not** a legacy DBFS mount (`/mnt/...`). You can also read an authorized `abfss://...` path where appropriate.

### 4.2. SQL approach — full Bronze/Silver/Gold pipeline

**Put the following statements in an SQL source file that belongs to a Lakeflow ETL pipeline.** This is **not** three SQL Job tasks and does **not** require manually defining task dependencies.

#### Bronze — read arriving files with Auto Loader

```sql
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
```

**Explanation:**

- `CREATE OR REFRESH STREAMING TABLE` declares a managed streaming target.
- `STREAM read_files(...)` invokes **Auto Loader** for incremental file ingestion.
- `format => 'json'` specifies the raw source format.
- `schema => ...` gives the raw schema explicitly, avoiding inference surprises in this example.
- Incoming raw fields are retained as strings; type conversion happens in Silver.

#### Silver — clean, cast, and enforce data quality

```sql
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
```

**Explanation:**

- `FROM STREAM bronze_claims` incrementally consumes Bronze records.
- `TRY_CAST` produces `NULL` for malformed numeric/date values rather than failing the whole query on the cast.
- `EXPECT ... ON VIOLATION DROP ROW` drops records with invalid claim IDs or negative/missing amounts **from Silver**. Bronze still retains their raw input.
- Additional validation, deduplication, or quarantine rules should be designed according to the project's requirements. **This example does not deduplicate by `claim_id`.**

#### Gold — precompute a business summary

```sql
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
```

**Explanation:**

- The Gold result is a **materialized view** because it computes an aggregate.
- Notice **no `STREAM` keyword** in its `SELECT` query.
- On updates, Databricks refreshes the view and may update it incrementally when eligible; **do not assume every Gold query will always be incrementally maintained**.

**Example output:**

| claim_status | total_claims | total_claim_amount |
| --- | ---: | ---: |
| APPROVED | 100 | 2000000.00 |
| PENDING | 40 | 800000.00 |
| REJECTED | 20 | 300000.00 |

The sample output is illustrative, not computed from the single JSON record above.

**Check the published datasets** (from a regular Databricks SQL query/editor after the pipeline succeeds):

```sql
SELECT * FROM main.insurance_demo.bronze_claims;
SELECT * FROM main.insurance_demo.silver_claims;
SELECT * FROM main.insurance_demo.gold_claims_by_status;
```

---

## 5. Create and run the Lakeflow SQL pipeline in the Azure Databricks UI

> Current UI labels can vary slightly by workspace release. The current Azure Databricks documentation describes the **Lakeflow Pipelines Editor**.

1. In the Azure Databricks workspace, click **New → ETL pipeline**. Alternatively, go to **Jobs & Pipelines → New → ETL Pipeline**.
2. Give it a meaningful name, such as **`claims_lakeflow_sql`**.
3. Confirm/configure the target **Unity Catalog catalog = `main`** and **schema = `insurance_demo`** (or substitute your actual names).
4. In the pipeline editor, choose **SQL** as the language for the source file, or add an existing SQL source file. Paste the Bronze, Silver, and Gold statements from Section 4.2 (or use the companion `.sql` file).
5. Use **serverless** pipeline compute if available and appropriate for the workspace. Other eligible pipeline compute choices depend on settings and workload.
6. Choose **Run** to start an update. Inspect the **pipeline graph**, dataset results, errors, and execution insights.
7. For production scheduling, use a **Lakeflow Job with a pipeline task**; choose triggered or continuous processing based on latency and cost needs.

The pipeline automatically infers dependencies:

```text
bronze_claims  --->  silver_claims  --->  gold_claims_by_status
```

**Important distinction:** Pipeline SQL source files define a **managed pipeline**. You don't need to execute each dataset definition as a regular standalone SQL notebook command. While Azure Databricks also supports standalone materialized-view/streaming-table creation through Databricks SQL in supported configurations, that is a separate management pattern.

---

## 6. SQL data-quality Expectations: three actions

| Desired behavior | SQL syntax | Effect |
| --- | --- | --- |
| **Warn / monitor** | `CONSTRAINT valid_amount EXPECT (amount >= 0)` | Retains invalid rows and records applicable quality metrics |
| **Drop** | `CONSTRAINT valid_amount EXPECT (amount >= 0) ON VIOLATION DROP ROW` | Excludes violating rows from the target |
| **Fail** | `CONSTRAINT valid_amount EXPECT (amount >= 0) ON VIOLATION FAIL UPDATE` | Fails the affected update when a row violates the rule |

Use **quarantine** only when you explicitly implement a route for invalid records; a generic `EXPECT` clause does not itself create a quarantine table.

---

## 7. CDC / SCD Type 1 and Type 2 with SQL `AUTO CDC`

### 7.1. Why `AUTO CDC`?

Suppose an upstream policy system produces events with **INSERT**, **UPDATE**, and **DELETE** operations. A simple append-only Silver streaming table does not automatically make those events into the correct latest state or history.

**`AUTO CDC`** applies ordered CDC changes into a managed target:

- **SCD Type 1:** Keep only the latest current version.
- **SCD Type 2:** Preserve prior versions with `__START_AT` and `__END_AT` validity columns.

**Prerequisite:** The following examples assume there is an **existing, accessible, append-only Delta table** `main.insurance_demo.policy_cdc_events`, containing:

```text
policy_id STRING, policy_status STRING, updated_at TIMESTAMP, operation STRING
```

Example data would contain one row per source change (not merely periodic current-state snapshots). These SQL snippets are **separate examples**; add them to a pipeline only after configuring a suitable CDC source. `AUTO CDC` requires **serverless pipelines or Pro/Advanced pipeline editions** where supported.

### 7.2. SQL — SCD Type 1

```sql
CREATE OR REFRESH STREAMING TABLE policy_current;

CREATE FLOW policy_scd1_flow AS AUTO CDC INTO policy_current
FROM STREAM(main.insurance_demo.policy_cdc_events)
KEYS (policy_id)
APPLY AS DELETE WHEN operation = 'DELETE'
SEQUENCE BY updated_at
COLUMNS * EXCEPT (operation, updated_at)
STORED AS SCD TYPE 1;
```

If a policy's status changes from `ACTIVE` to `CANCELLED`, the current table keeps the latest status (subject to event ordering).

### 7.3. SQL — SCD Type 2

```sql
CREATE OR REFRESH STREAMING TABLE policy_history;

CREATE FLOW policy_scd2_flow AS AUTO CDC INTO policy_history
FROM STREAM(main.insurance_demo.policy_cdc_events)
KEYS (policy_id)
APPLY AS DELETE WHEN operation = 'DELETE'
SEQUENCE BY updated_at
COLUMNS * EXCEPT (operation, updated_at)
STORED AS SCD TYPE 2;
```

If a policy changes status, Type 2 writes a new version and closes the previous version. An illustrative history is:

| policy_id | policy_status | __START_AT | __END_AT |
| --- | --- | --- | --- |
| P001 | ACTIVE | 2026-12-01 | 2026-12-10 |
| P001 | CANCELLED | 2026-12-10 | NULL |

**Important:** In the actual target, `__START_AT` and `__END_AT` use a type compatible with your sequencing expression (here, `TIMESTAMP`). The example table above displays just dates for readability. Use a deterministic sequencing expression such as `SEQUENCE BY STRUCT(updated_at, event_id)` when timestamps can tie and a stable event ID exists.

**Migration reminder:** Older DLT notes use `APPLY CHANGES INTO`. The recommended newer Lakeflow interface is **`AUTO CDC`**; the old interface remains supported but is no longer preferred for new code.

---

## 8. Equivalent Python version (`pyspark.pipelines`)

Use the **modern** import instead of the older `import dlt` API. These definitions produce analogous datasets, with `_py` suffixed names so they don't conflict with the SQL sample:

```python
from pyspark import pipelines as dp
from pyspark.sql.functions import col, trim, upper, count, sum as spark_sum

RAW_SCHEMA = (
    "claim_id STRING, policy_id STRING, claim_amount STRING, "
    "claim_status STRING, claim_date STRING"
)
SOURCE = "/Volumes/main/insurance_demo/landing/claims/"

@dp.table(name="bronze_claims_py")
def bronze_claims_py():
    return (
        spark.readStream.format("cloudFiles")
        .option("cloudFiles.format", "json")
        .schema(RAW_SCHEMA)
        .load(SOURCE)
    )

@dp.table(name="silver_claims_py")
@dp.expect_or_drop("valid_claim_id", "claim_id IS NOT NULL")
@dp.expect_or_drop(
    "non_negative_amount",
    "claim_amount IS NOT NULL AND claim_amount >= 0"
)
def silver_claims_py():
    return (
        spark.readStream.table("bronze_claims_py")
        .select(
            col("claim_id").cast("bigint").alias("claim_id"),
            col("policy_id").cast("bigint").alias("policy_id"),
            col("claim_amount").cast("decimal(18,2)").alias("claim_amount"),
            upper(trim(col("claim_status"))).alias("claim_status"),
            col("claim_date").cast("date").alias("claim_date")
        )
    )

@dp.materialized_view(name="gold_claims_by_status_py")
def gold_claims_by_status_py():
    return (
        spark.read.table("silver_claims_py")
        .groupBy("claim_status")
        .agg(
            count("*").alias("total_claims"),
            spark_sum("claim_amount").alias("total_claim_amount")
        )
    )
```

> For malformed values, the SQL example explicitly uses `TRY_CAST`. In Python, `.cast(...)` may behave differently depending on ANSI settings. For identical error-tolerant behavior, use SQL `try_cast(...)` expressions in the Python DataFrame transformation, then apply Expectations.

---

## 9. Old DLT → newer Lakeflow syntax mapping

| Legacy DLT form | Newer Lakeflow recommendation |
| --- | --- |
| Product name: Delta Live Tables | Lakeflow Spark Declarative Pipelines / Lakeflow pipelines |
| Python `import dlt` | Python `from pyspark import pipelines as dp` |
| `@dlt.table` for streaming output | `@dp.table` |
| `@dlt.table` for batch/materialized output | `@dp.materialized_view` |
| `dlt.read_stream('bronze')` | `spark.readStream.table('bronze')` |
| `dlt.read('silver')` | `spark.read.table('silver')` |
| SQL `CREATE STREAMING LIVE TABLE` | `CREATE OR REFRESH STREAMING TABLE` |
| SQL `CREATE LIVE TABLE` | `CREATE OR REFRESH MATERIALIZED VIEW` |
| `LIVE.` table references | Target catalog/schema defaults or qualified table references |
| SQL `cloud_files(...)` | `STREAM read_files(...)` for SQL Auto Loader ingestion |
| SQL `APPLY CHANGES INTO` | `CREATE FLOW ... AS AUTO CDC INTO` |

**Note:** Many legacy statements still execute in older pipelines. The table reflects the **recommended style for new code**, not a claim that every old syntax form is invalid.

---

## 10. Lakeflow pipelines vs. regular Databricks Jobs vs. ADF

| Topic | Lakeflow pipelines | Databricks/Lakeflow Jobs | Azure Data Factory |
| --- | --- | --- | --- |
| Primary purpose | Define and maintain ETL datasets/dataflows | Orchestrate Databricks tasks/workflows | Orchestrate data integration across services |
| Native Bronze → Silver dependencies | Automatically derived from dataset definitions | Explicit task graph | Explicit activity graph |
| Data quality | Built-in Expectations | Custom checks or referenced pipeline | Custom activities/data flows/validation |
| Auto Loader / streaming | First-class declarative support | Run notebooks/pipelines using such features | Commonly launches Databricks processing |
| Best fit | Managed data transformation with incremental processing | Schedule and coordinate Databricks workloads | Cross-platform ingestion and orchestration |

**Production example:** ADF copies data from an on-premises source to ADLS → a Lakeflow Job starts a Lakeflow pipeline → the pipeline incrementally builds Bronze/Silver/Gold → the job triggers downstream reporting steps.

---

## 11. Practical limitations and interview traps

1. **DLT wasn't only renamed:** The modern recommended Python package and SQL syntax also changed; distinguish *product evolution* from a purely cosmetic rename.
2. **SQL execution order isn't the pipeline order:** Dependencies are inferred from referenced datasets, even if definitions are written in a different order.
3. **`STREAM` is a semantics choice, not just a keyword to add everywhere:** Use it for appropriate streaming inputs; don't use it for the Gold materialized-view query.
4. **New files ≠ CDC:** Auto Loader notices new arriving files; if those contain updates/deletes to existing business entities, you must implement appropriate CDC/upsert handling.
5. **Gold refresh isn't always incremental:** Materialized-view refresh behavior depends on query support and source changes.
6. **Expectations ≠ automatic quarantine:** `EXPECT`, `DROP ROW`, and `FAIL UPDATE` are native; quarantine requires additional logic.
7. **SCD Type 2 needs a sequenced change feed:** Event ordering, duplicates, and deletes need explicit design.
8. **Unity Catalog volumes aren't mounts:** Prefer governed volume paths or authorized cloud URIs rather than assuming `/mnt/` mounts.
9. **Compute matters:** Serverless pipeline compute simplifies infrastructure. Classic pipeline compute/edition availability and features can depend on workspace configuration.
10. **Managed pipelines aren't general-purpose orchestrators:** Use ADF or Lakeflow Jobs where you need cross-service control flow.

---

## 12. Interview-ready answers

**Q1. What is Lakeflow Spark Declarative Pipelines?**  
**A:** It is Azure Databricks' managed framework for declarative batch and streaming ETL. We define streaming tables and materialized views in SQL or Python. Databricks handles the dependency graph, updates, monitoring, and supported data-quality and CDC functionality.

**Q2. Difference between streaming table and materialized view?**  
**A:** A streaming table incrementally handles new input records, typically for append-only ingestion and transformations. A materialized view stores precomputed analytical results and refreshes them to reflect upstream changes, sometimes incrementally.

**Q3. How do you ingest ADLS JSON files using Lakeflow SQL?**  
**A:** Define a Bronze streaming table with `CREATE OR REFRESH STREAMING TABLE ... AS SELECT * FROM STREAM read_files('/Volumes/...', format => 'json')`. The streaming `read_files` path invokes Auto Loader.

**Q4. How is Silver data quality handled?**  
**A:** Declare SQL Expectations such as `CONSTRAINT valid_id EXPECT (claim_id IS NOT NULL) ON VIOLATION DROP ROW`, and optionally fail an update for critical violations.

**Q5. What does `AUTO CDC` provide?**  
**A:** It applies ordered change events by business key. SCD Type 1 maintains current values; SCD Type 2 preserves history, with system-managed validity columns.

**Q6. Do you need ADF for every Lakeflow pipeline?**  
**A:** No. Databricks can run and schedule a pipeline itself or through Lakeflow Jobs. ADF is useful when your end-to-end orchestration spans services and sources outside Databricks.

**Q7. Can I use SQL only, without Python?**  
**A:** Yes. A Lakeflow pipeline can be defined entirely in SQL using streaming tables, materialized views, Expectations, and AUTO CDC. The SQL files are configured as sources of an ETL pipeline.

---

## 13. Official Azure Databricks references

- [Develop Lakeflow pipelines code with SQL](https://learn.microsoft.com/en-us/azure/databricks/ldp/developer/sql-dev)
- [Develop and debug ETL pipelines in Lakeflow Pipelines Editor](https://learn.microsoft.com/en-us/azure/databricks/ldp/multi-file-editor)
- [Manage data quality with Expectations](https://learn.microsoft.com/en-us/azure/databricks/ldp/expectations)
- [AUTO CDC and AUTO CDC FROM SNAPSHOT](https://learn.microsoft.com/en-us/azure/databricks/ldp/cdc)
- [`read_files` function](https://learn.microsoft.com/en-us/azure/databricks/sql/language-manual/functions/read_files)
- [Lakeflow pipelines Python API](https://learn.microsoft.com/en-us/azure/databricks/ldp/developer/python-ref)
- [Lakeflow pipelines best practices](https://learn.microsoft.com/en-us/azure/databricks/ldp/best-practices)

> The examples are reference templates. They were checked against documentation, but **not executed against a live Azure Databricks workspace**. Adjust catalog names, permissions, volume paths, and pipeline configuration before running in your environment.
