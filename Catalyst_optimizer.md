- If you are using SQL queries, DataFrames, or Datasets → Catalyst Optimizer is always involved.
- If you are using only RDD API (low-level Spark) → Catalyst Optimizer is not used. Execution plan is much simpler (RDD lineage → DAG scheduler → stages → tasks).
-------

## Catalyst Optimizer
- In the Spark SQL architecture, the Catalyst Optimizer is the component responsible for converting the resolved logical plan into an optimized logical plan.
- After that, the optimized logical plan is transformed into one or more physical plans, and Spark chooses the best one to execute.
- So the flow is:
-------------
### Unresolved Logical Plan → (Analyzer) → Resolved Logical Plan → (Catalyst Optimizer) → Optimized Logical Plan → (Planner) → Physical Plan → Execution

---------------
### Optimization techniques used by catalyst optimizer:-
  ### 1. Predicate Pushdown --> Move filters closer to data source to reduce scan.
  ### 2. Constnt Folding --> `SELECT 2+3 → SELECT 5`
  ### 3. Column Pruning --> Drop unused columns.
  ### 4. Partition Pruning --> Skip partitions based on filter conditions.
  ### 5. Join strategy  --> Decides an initial join strategy (e.g., shuffle join, broadcast join)

-----------------------
#### Notes:-
- All these plans are prepared on the Driver side
- The Catalyst Optimizer, Analyzer, and Planner are all components of the Spark SQL engine (part of the Driver).
- All plan preparation (unresolved → resolved → optimized → physical) happens on the Driver via Spark SQL engine.
- The Catalyst Optimizer + Logical/Physical Plans part belongs specifically to the Spark SQL architecture (which also covers DataFrame & Dataset APIs, since they are built on top of Spark SQL).
- Catalyst optimzer works before execution (compile-time). AQE (Adaptive Query Execution) Works during execution (runtime).
-----------
