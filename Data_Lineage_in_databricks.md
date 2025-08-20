### 📌 Data Lineage in Databricks

### **Data lineage** = visibility into **where data came from, how it moved, and how it was transformed** across your pipelines.

In **Databricks**, lineage is provided via **Unity Catalog**:

* Captures lineage **at table, column, and notebook/job level** automatically.
* Shows both **upstream** (source) and **downstream** (consumers).
* Works across **SQL, Python, R, and Scala** code in Databricks.
* Available in the **Catalog Explorer UI** and via **REST APIs**.

---

### 🔹 Example in Practice

If you run this in a notebook:

```sql
CREATE TABLE sales_gold AS
SELECT customer_id, SUM(amount) as total
FROM sales_silver
GROUP BY customer_id;
```

Databricks lineage will show:

* **sales\_gold** (target) is created from **sales\_silver** (source).
* Column mapping: `sales_gold.customer_id` ← `sales_silver.customer_id`.

You can then open **Catalog Explorer → Lineage** and visually see the flow.

---

## IMP: 🔹 Why it’s useful

* **Impact analysis** → if a source column changes, you know what downstream jobs/tables are affected.
* **Governance & compliance** → track sensitive data movement (PII).
* **Debugging** → trace back how a wrong value was produced.

---

### 🔹 “Have you worked on it?” (Interview style answer)

👉 You can say:
*"Yes, I have worked with Databricks Unity Catalog’s built-in data lineage. We used it to track transformations in our medallion architecture (Bronze → Silver → Gold). It helped us in impact analysis — for example, when the schema of a Bronze table changed, we could easily see which Silver and Gold tables were affected and update the pipelines accordingly."*

---

Do you want me to also give you a **short 2–3 line interview-ready answer** you can directly use?
