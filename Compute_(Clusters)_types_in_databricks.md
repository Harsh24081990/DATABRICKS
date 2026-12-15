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

These categories describe the workloads.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1



## **2. Two types based on infrastructure management**

| Classic Compute                             | Serverless Compute                                    |
| ------------------------------------------- | ----------------------------------------------------- |
| You configure clusters and resources        | Databricks manages infrastructure                     |
| Choose VM types, worker count, runtime      | Automatic resource provisioning and scaling           |
| More configuration control                  | Less infrastructure management                        |
| Available for notebooks, jobs and pipelines | Available for supported notebooks, jobs and pipelines |

SQL warehouses also have three variants: **Classic, Pro and Serverless**.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1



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

Also, **Standard and Dedicated are compute access modes**, not separate compute types.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn

------

broadly. In Azure Databricks, compute refers to the processing resources used to execute workloads.
- Classic Compute: Runs on clusters (driver + worker nodes).
- Serverless Compute: Databricks manages the underlying compute infrastructure automatically.
- SQL Warehouse: Specialized compute for SQL queries.
In short: A cluster is a type of compute, but not all compute is a user-managed cluster.

------------

