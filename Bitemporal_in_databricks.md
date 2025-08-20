### In **Databricks (Delta Lake)**, **bitemporal** means managing data along **two timelines** at the same time:

1. **Valid Time (Business Time)**

   * When the data is actually true in the real world (e.g., a customer’s address is valid from Jan–Mar).

2. **Transaction Time (System Time)**

   * When the data was recorded/changed in the database (e.g., we inserted the address on Feb 5th).

---

### 🔹 Why bitemporal?

* Useful in **auditing, compliance, and slowly changing data** scenarios.
* Lets you answer questions like:

  * *“What did we believe on Feb 5 about the customer’s address valid on Jan 20?”*
  * *“What was the actual correct address on Jan 20, regardless of when we recorded it?”*

---

### 🔹 How Databricks supports it

* **Delta Lake** already supports **transaction time** via its **time travel & logs**.
* To add **valid time**, you model tables with **two timestamp columns**:

  * `valid_from`, `valid_to` → represent the business validity period.
  * `recorded_at` (or use Delta version) → represents system time.
* Together, this makes the table **bitemporal**.

Example schema:

```sql
CREATE TABLE customer_address (
  customer_id STRING,
  address STRING,
  valid_from DATE,
  valid_to DATE,
  recorded_at TIMESTAMP
) USING DELTA;
```

---

👉 So in short:
**Bitemporal = ability to track both "when was it true in the business sense" and "when did the system know about it" inside the same Delta table.**

Do you want me to show you a **practical example with data updates + queries** for bitemporal in Databricks?

-----------
#### Bitemporal modeling
Information modeling technique with two timelines to enable handling of historical data, so that information can be recreated for given points in time.

----------
