Azure tool --> Azure Purview. Other tool --> Collibra. 

------------
In Databricks, the equivalent tool for tracking Data Lineage is **Unity Catalog (UC) – Data Lineage**.

It is a built-in data governance feature of Databricks, similar in purpose to the lineage capabilities of Microsoft Purview and Collibra.

### **1. What is Data Lineage?**

Data Lineage tracks **where data comes from, how it is transformed, and where it goes**.

For example:

**ADLS Gen2**

Raw employee CSV files

**Bronze Table**

Raw ingestion

**Silver Table**

Cleaning, filtering, joining

**Gold Table**

Business aggregations

**Power BI Dashboard**

Reporting

Illustrative end-to-end data flow. Actual lineage visibility depends on supported integrations and captured operations.

Unity Catalog can capture lineage between supported Databricks tables, columns, views, notebooks, and jobs.

### **2. How to view Data Lineage in Databricks**

1. Open **Databricks Workspace → Catalog**.
2. Select your catalog, schema, and table.
3. Open the **Lineage** tab.
4. View upstream and downstream dependencies.

For example, selecting `main.gold.sales_summary` can show which Silver and Bronze tables contribute to it.

### **3. Types of lineage supported**

| Type                 | What it tracks                                                     |
| -------------------- | ------------------------------------------------------------------ |
| Table-level          | Which source tables feed target tables                             |
| Column-level         | Which source columns contribute to target columns                  |
| Job/Notebook lineage | Which jobs or notebooks read or write data                         |
| External lineage     | Relationships with external systems, where supported or registered |

Unity Catalog automatically captures supported Databricks operations. External systems such as ADF and Power BI may require additional integration or lineage metadata; their complete lineage is not necessarily captured automatically.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1



### **4. Can we query lineage using SQL?**

Yes. Unity Catalog provides system tables:

```
SELECT *
FROM system.access.table_lineage
WHERE target_table_full_name = 'main.gold.sales_summary';
```

For column-level lineage:

```
SELECT *
FROM system.access.column_lineage
WHERE target_table_full_name = 'main.gold.sales_summary';
```

These queries require appropriate permissions to access the system tables.

### **5. Interview-ready answer**

> "In Databricks, we use **Unity Catalog Data Lineage** to track the flow of data from source to target. It automatically captures supported table-level and column-level lineage, including dependencies involving notebooks and jobs. We can visualize upstream and downstream dependencies using the Lineage tab in Catalog Explorer, or query lineage using Unity Catalog system tables. This helps us perform impact analysis, troubleshooting, auditing, and identifying dependencies before making code or schema changes."

**Remember:**

- **Microsoft Purview / Collibra:** Enterprise-wide data governance and cataloging platforms.
- **Databricks Unity Catalog:** Native Databricks governance, data discovery, and lineage solution.

Unity Catalog lineage can also be integrated with broader governance platforms such as Microsoft Purview, subject to integration capabilities and limitations.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn



Official documentation: [Databricks – Data Lineage in Unity Catalog](https://learn.microsoft.com/en-us/azure/databricks/data-governance/unity-catalog/data-lineage?utm_source=chatgpt.com)
