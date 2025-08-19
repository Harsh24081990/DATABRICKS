# Time Travel Feature

### While working with databricks DELTA format, this is an important feature which allows us to view or rollback any table to some previous version or timestamp. 

### To Revert the changes (update/delete) done on the tables. 
```describe history <table_name>``` ---> gives the complete history of table in form of version numbers. (every update is captured in one version)

### To see the previous data, use :- 
- ```version as of```
- ```timestamp as of```

- ```select * from table version as of 0 (or 1 or n)```
- ```select * from table timestamp as of '2024-04-07T.....'```

*** To restore the table to some previous state :- 
- ```RESTORE table to version as of 0```
- ```RESTORE table to timestamp as of '2024--```
---------------
### NOTES:-
- Under the hood each update/operation on the deltalake table,, creates one separate parquet files inside "<table_name>" folder, in order to keep track of all the changes.  
- Also multiple change logs  file will be created in a folder called "_delta_logs" inside "<table_name>" folder for the exact operations or updates performed on the files.  T
- This folder creates ".JSON" file for each and every versions. 
- over the period of time, auto check point is created to avoid creating huge number of logs. so by combine info of multiple .json file a ".checkpoint" file gets created. 
- Another file is present in delta_logs folder with ".crc" extension. CRC file ---> cyclic redundancy check.
----------------
### NOTES:-
- Time travel feature depends on the **Delta transaction logs (json) + Actual data file (parquet)**
- Default retention period of these logs are **90 days**. but can be increased using :-
- ```SET spark.databricks.delta.logRetentionDuration = '365 days';```
- Vacuum command is used for clearing data files (.parquet) for which default value is **7 days** (i.e. older than 7 days files will be deleted if ran this command without giving RETAIN value)
	

## VACUUM  Command

- Spark does not delete the older data files (.parquet) automatically. however logs files (.json) are automatically deleted after the retention period (90 days by default).
- So we need to clean up the datafile (parquet file) manually. we can use it using VACUUM command which will delete the data files which are out of retention period. (Default retention period is 7 days  for vacuum command.)
- ```VACUUM <table_name>``` 

### NOTES:-
- In Databricks/Delta Lake, the VACUUM command’s retention period can be changed with the RETAIN clause:
- ```VACUUM table_name RETAIN 48 HOURS;```
- If you run VACUUM with 7 days (default) → the old data files get deleted after 7 days. Now the history will be visible for that table, but if we try to rollback to any date older than 7 days, the rollback will fail because the file itself is not present. 
----------------------------------------

#### QUE: If you are running a VACCUM command on a table which was created and loaded 7 days before and no changes or updates on that table after that, what will happen to that file ?
#### ANS: 
If your table was created & loaded 7 days ago and no updates/inserts/deletes happened after that:
	• When you run VACUUM, the original data files (older than 7 days) will be deleted permanently from storage.
	• The table will still be usable, but you will lose the ability to time travel to versions older than 7 days.

#### QUE: What If we use ---> VACUUM table_name RETAIN 0 HOURS; ?
#### ANS: 
• Spark/Delta immediately deletes all old files that are no longer needed for the latest snapshot.
• It ignores the default 7-day safety period, so time travel will break instantly (you cannot query old versions).
Note:-
When you run VACUUM:
	• Only the obsolete files (not referenced in the latest snapshot --> Spark looks at the _delta_log/ to know the latest snapshot) are deleted.
	• Older versions of files are needed only for time travel.
The files that represent the current snapshot are kept, so the table remains usable.

----------------
