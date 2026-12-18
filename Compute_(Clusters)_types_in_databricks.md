**In Spark (open-source Apache Spark)** — broadly 3 types based on how they run:

1. **Standalone Cluster**

   * Spark’s built-in cluster manager.
   * Simple, no external dependency.

2. **YARN Cluster**

   * Uses Hadoop YARN as the resource manager.
   * Common in on-prem and Hadoop environments.

3. **Mesos / Kubernetes Cluster**

   * Mesos (less common now) or Kubernetes for containerized deployments.

---

**In Databricks** — clusters are classified differently:

1. **Interactive Clusters** (a.k.a. All-purpose clusters)

   * Created manually from the **Compute** pane.
   * Used for developing, debugging, running ad-hoc queries, notebooks.
   * Stay alive until you terminate them.

2. **Job Clusters**

   * Created automatically by a **job** (e.g., scheduled or triggered from ADF).
   * Spins up before the job, shuts down after completion.
   * Config defined in the job JSON.

3. **High Concurrency Clusters**

   * Special type of interactive cluster allowing multiple users/notebooks to share resources efficiently.
   * Often used for BI tools like Power BI + Databricks SQL Analytics.

---

Here’s the mapping between **Databricks cluster types** and the **underlying Spark cluster managers** they use internally:

| **Databricks Cluster Type**   | **Purpose**                               | **Underlying Spark Cluster Manager**                                                 | **Notes**                                                |
| ----------------------------- | ----------------------------------------- | ------------------------------------------------------------------------------------ | -------------------------------------------------------- |
| **Interactive (All-purpose)** | Development, exploration, debugging       | **Databricks’ own cluster manager** (built on top of Apache Spark’s Standalone mode) | Managed by Databricks; you don’t see YARN/Mesos.         |
| **Job Cluster**               | Automated jobs (ADF, Databricks Jobs API) | **Databricks’ own cluster manager**                                                  | Created per job run; automatically terminated after run. |
| **High Concurrency Cluster**  | Multi-user, BI tool connections           | **Databricks’ own cluster manager**                                                  | Uses fine-grained resource sharing + security isolation. |

💡 **Key point:**
Even though Spark itself supports **Standalone**, **YARN**, **Kubernetes**, and **Mesos**, in **Azure Databricks** you don’t directly choose these — you always get **Databricks’ managed Standalone-like cluster manager**, fully abstracted from you.

-----------------

In **Azure Databricks (paid/enterprise version)**, compute can be classified in two ways: **by workload (4 main types)** and **by infrastructure management (2 types)**.

## **1. Four main compute types (based on workload)**

| Compute type               | Purpose                             | Example                                             |
| -------------------------- | ----------------------------------- | --------------------------------------------------- |
| **1. All-Purpose Compute** | Interactive development and testing | Running PySpark notebooks                           |
| **2. Jobs Compute**        | Automated and scheduled workloads   | Daily ETL pipelines                                 |
| **3. SQL Warehouse**       | SQL queries, BI, reporting          | Power BI dashboards                                 |
| **4. Pipeline Compute**    | Declarative data pipelines          | Lakeflow Spark Declarative Pipelines (formerly DLT) |

----




## **2. Two types based on infrastructure management**

| Classic Compute                             | Serverless Compute                                    |
| ------------------------------------------- | ----------------------------------------------------- |
| You configure clusters and resources        | Databricks manages infrastructure                     |
| Choose VM types, worker count, runtime      | Automatic resource provisioning and scaling           |
| More configuration control                  | Less infrastructure management                        |
| Available for notebooks, jobs and pipelines | Available for supported notebooks, jobs and pipelines |

SQL warehouses also have three variants: **Classic, Pro and Serverless**


## **3. Practical production examples**

- **Development:** Use All-Purpose Compute or Serverless Notebooks.
- **Production ETL:** Use Jobs Compute or Serverless Jobs.
- **Reporting:** Use Serverless SQL Warehouse.
- **Managed declarative pipelines:** Use Serverless Pipeline Compute where supported.

## **4. Interview-ready answer**

> Azure Databricks has four major compute categories based on workload: All-Purpose Compute for interactive development, Jobs Compute for production ETL workloads, SQL Warehouses for analytics and reporting, and Pipeline Compute for declarative pipelines.
>
> From an infrastructure perspective, compute can be Classic or Serverless. Classic provides more configuration control, whereas Serverless automatically manages the infrastructure and scaling.

**Important interview point:** All-Purpose and Jobs Compute are different workload categories, while Classic and Serverless describe how the underlying compute is managed.

Also, **Standard and Dedicated are compute access modes**, not separate compute types.

------

broadly. In Azure Databricks, compute refers to the processing resources used to execute workloads.
- Classic Compute: Runs on clusters (driver + worker nodes).
- Serverless Compute: Databricks manages the underlying compute infrastructure automatically.
- SQL Warehouse: Specialized compute for SQL queries.
In short: A cluster is a type of compute, but not all compute is a user-managed cluster.

------------

## QUE: generally in production env. we schedule jobs on job cluster or or serverless cluster ?

In **Azure Databricks production environments**, both **Classic Jobs Compute (Job Cluster)** and **Serverless Compute** are used.

However, **Databricks currently recommends Serverless Compute for most new production jobs**, provided the workload is supported.


## **1. Job Cluster vs Serverless Compute**

| Feature                     | Classic Job Cluster                  | Serverless Compute        |
| --------------------------- | ------------------------------------ | ------------------------- |
| Production usage            | Yes                                  | Yes                       |
| Infrastructure              | You configure the cluster            | Databricks manages it     |
| Cluster sizing              | Select VM type, workers, autoscaling | Automatically managed     |
| Databricks Runtime          | You select the version               | Automatically managed     |
| Photon                      | Configurable                         | Automatically enabled     |
| Custom Spark configurations | More control                         | Limited                   |
| Startup                     | Cluster provisioning required        | Managed automatically     |
| Best suited for             | Specialized/custom workloads         | Most modern ETL workloads |

## **2. Which should we use in production?**

**Scenario 1: Daily ETL pipeline**

ADLS Gen2 → Bronze → Silver → Gold

**Recommended: Serverless Jobs**, when supported.

Why? No cluster sizing, automatic scaling, and less infrastructure management.

**Scenario 2: Job requiring custom configurations**

Suppose your ETL pipeline requires specific Spark configurations, RDD APIs, custom cluster initialization scripts, or specialized dependencies.

**Recommended: Classic Jobs Compute**, because serverless does not support all these capabilities.



**Scenario 3: SQL reporting jobs**

**Recommended: SQL Warehouse**, generally Serverless SQL Warehouse where supported.

## **3. How do we schedule production jobs?**

In Azure Databricks:

1. Navigate to **Jobs & Pipelines → Create Job**.
2. Add a Notebook, Python, or SQL task.
3. Select the appropriate compute (Serverless, Classic Jobs Compute, or SQL Warehouse, depending on task type).
4. Configure the schedule, such as daily at 2 AM.
5. Configure retries, notifications, and permissions.

A production job can also contain multiple tasks using different compute types.

## **4. Interview-ready answer**

> In Azure Databricks production environments, we generally use Serverless Compute or Classic Jobs Compute for scheduled ETL pipelines.
>
> Databricks recommends Serverless Compute for most new workloads because it automatically manages infrastructure, scaling, and runtime optimization.
>
> However, when a workload requires custom Spark configurations, specialized libraries, or compute-level control, we use Classic Jobs Compute.
>
> We avoid All-Purpose Compute for scheduled production ETL jobs because it is primarily intended for interactive development.

**Important for interviews:** Classic Jobs Compute is still widely used in established enterprise projects, so you should understand both. The choice depends on workload compatibility, cost, performance SLAs, and infrastructure requirements.

For scheduled batch workloads on serverless, Databricks also recommends evaluating **Standard mode** for potentially lower costs, rather than always using the default Performance-Optimized mode.

---

## QUE: is serverless newly added feature in databricks ?

**Yes, Serverless Compute is relatively new in Azure Databricks compared with traditional Job Clusters.** However, it has been available for several years.

## **Azure Databricks Serverless – Timeline**

| Year             | Development                                                                        |
| ---------------- | ---------------------------------------------------------------------------------- |
| **2022**         | Serverless SQL Warehouses introduced in Public Preview.                            |
| **2023**         | Serverless SQL Warehouses became Generally Available (GA).                         |
| **July 2024**    | Serverless Compute for Jobs, Notebooks and DLT became GA.                          |
| **October 2024** | Serverless Compute started becoming enabled by default for eligible accounts.      |
| **2025–2026**    | Further enhancements in performance, workload support and serverless capabilities. |

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+3

## **What does this mean for production projects?**

**Before 2024:** Most Azure Databricks production ETL pipelines used traditional Job Clusters.

**From July 2024 onward:** Serverless Jobs became a generally available alternative.

**In 2026:** Both are valid production choices. Serverless is recommended for many new ETL workloads, while traditional Job Clusters remain useful when custom configurations and greater infrastructure control are required.

### **Senior Data Engineer interview answer**

> Traditionally, we used Classic Jobs Compute to run production ETL pipelines in Azure Databricks.
>
> Serverless Compute for Jobs became generally available in July 2024. It allows Databricks to automatically manage infrastructure, scaling and runtime versions.
>
> For newer projects, we can use Serverless Jobs when supported. However, many existing enterprise projects still use traditional Job Clusters due to custom configurations, infrastructure requirements and existing architecture.

**Important:** Serverless does not mean there are no clusters or servers. It means **Databricks manages the underlying compute infrastructure instead of the data engineer.**

-----------

