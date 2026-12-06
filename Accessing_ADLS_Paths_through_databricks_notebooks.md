# **Accessing ADLS Gen2 from Azure Databricks — Complete Notes**

These notes cover the **three commonly used approaches to access ADLS Gen2 from Databricks**, including architecture, authentication, configurations, PySpark syntax, production scenarios, troubleshooting, and interview questions.

Recommended for new production projects

**Unity Catalog Volumes** are generally preferred for file-based access. DBFS mounting is a legacy approach, while direct ABFSS access remains supported in suitable configurations.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1



# Azure Databricks – Accessing ADLS Gen2

## 1. Overview

There are three common approaches to access Azure Data Lake Storage Gen2 (ADLS Gen2) files from Databricks:

1. **DBFS Mounting:** Access ADLS using a mounted path such as `/mnt/raw/`.
2. **Direct ABFSS Path:** Access ADLS directly using its cloud storage URI.
3. **Unity Catalog Volumes:** Access ADLS files through governed paths such as `/Volumes/catalog/schema/volume/`.

### Comparison

| Feature                      | DBFS Mounting               | Direct ABFSS                               | UC Volume             |
| ---------------------------- | --------------------------- | ------------------------------------------ | --------------------- |
| Access path                  | `/mnt/raw/`                 | `abfss://...`                              | `/Volumes/...`        |
| Authentication               | Typically Service Principal | Service Principal or UC Storage Credential | UC Storage Credential |
| Unity Catalog governance     | No                          | Possible                                   | Yes                   |
| Centralized file permissions | Limited                     | Depends on configuration                   | Yes                   |
| Production preference        | Legacy                      | Situational                                | Recommended           |
| Main use                     | Existing projects           | Direct path access                         | Modern data pipelines |

**Important:** A file remains in ADLS regardless of the access method. Mounting and Volumes do not automatically copy ADLS data into Databricks.

---

## 2. Method 1 – DBFS Mounting (Legacy Approach)

### What is Mounting?

Mounting creates a link between ADLS and Databricks File System (DBFS).

Instead of using the complete ADLS URL, developers can access files using a shorter mounted path.

**Actual ADLS path:**

```
abfss://raw@mystorage.dfs.core.windows.net/employees.csv
```

**Mounted path:**

```
/mnt/raw/employees.csv
```

Both refer to the same underlying ADLS file.

### Architecture

```
ADLS Gen2
    |
    | Authentication (Service Principal)
    |
DBFS Mount
    |
    | /mnt/raw/
    |
Databricks Notebook
    |
    | spark.read.csv(...)
    |
Spark DataFrame
```

### Prerequisites

- ADLS Gen2 Storage Account and Container.
- Microsoft Entra ID Service Principal (App Registration).
- Appropriate Azure storage permissions, for example Storage Blob Data Reader or Contributor.
- Databricks Secret Scope to store the client secret.
- A compatible Databricks compute environment that supports DBFS mounts.

### Configuration Steps

**Step 1: Create a Service Principal in Azure**

Navigate to:

`Azure Portal → Microsoft Entra ID → App registrations → New registration`

Obtain:

- Application (Client) ID
- Directory (Tenant) ID
- Client Secret

**Step 2: Grant ADLS permissions**

Go to:

`Storage Account → Access Control (IAM) → Add Role Assignment`

Assign the Service Principal:

- `Storage Blob Data Reader` for read-only access.
- `Storage Blob Data Contributor` for reading and writing.

Storage firewalls and ADLS ACLs must also permit access where applicable.

**Step 3: Store the client secret**

Store the Client Secret in a Databricks Secret Scope. The scope can be Databricks-backed or integrated with Azure Key Vault.

Example:

```
client_secret = dbutils.secrets.get(
    scope="adls-secret-scope",
    key="client-secret"
)
```

Never hardcode a production client secret inside a notebook.

**Step 4: Configure authentication and mount ADLS**

```
configs = {
    "fs.azure.account.auth.type": "OAuth",

    "fs.azure.account.oauth.provider.type":
    "org.apache.hadoop.fs.azurebfs.oauth2.ClientCredsTokenProvider",

    "fs.azure.account.oauth2.client.id":
    "<client-id>",

    "fs.azure.account.oauth2.client.secret":
    dbutils.secrets.get(
        scope="adls-secret-scope",
        key="client-secret"
    ),

    "fs.azure.account.oauth2.client.endpoint":
    "https://login.microsoftonline.com/<tenant-id>/oauth2/token"
}

dbutils.fs.mount(
    source="abfss://raw@mystorage.dfs.core.windows.net/",
    mount_point="/mnt/raw",
    extra_configs=configs
)
```

Replace the example IDs, storage account, and scope with values from your environment.

**Step 5: Read the mounted file**

```
df = spark.read \
    .option("header", "true") \
    .csv("/mnt/raw/employees.csv")

display(df)
```

**Step 6: Check existing mounts**

```
display(dbutils.fs.mounts())
```

**Step 7: List files**

```
display(dbutils.fs.ls("/mnt/raw/"))
```

**Step 8: Refresh mounts on another running cluster**

```
dbutils.fs.refreshMounts()
```

**Step 9: Unmount (administrative operation only)**

```
dbutils.fs.unmount("/mnt/raw")
```

Do not unmount while production jobs are using the mounted path.

### Advantages

- Short and easy-to-understand paths.
- Existing legacy pipelines can reuse mounted paths.
- Simplifies storage URLs within notebooks.

### Disadvantages

- Deprecated for new Databricks projects.
- Not supported on Databricks serverless compute.
- Does not provide native Unity Catalog governance.
- Permissions can be too broad across workspace users.
- Credential rotation and mount maintenance can be difficult.

**Production usage:** Mainly for maintaining older projects. Avoid implementing new DBFS mounts.

---

## 3. Method 2 – Direct ABFSS Path

### What is Direct ABFSS Access?

Instead of creating a mount, Databricks accesses ADLS directly using the complete storage path.

ABFSS stands for **Azure Blob File System Secure**.

### Syntax

```
abfss://<container>@<storage-account>.dfs.core.windows.net/<file-path>
```

Example:

```
abfss://raw@mystorage.dfs.core.windows.net/employees.csv
```

### Architecture

```
ADLS Gen2
    |
    | ABFSS URL
    | Authentication & Authorization
    |
Databricks Notebook
    |
Spark DataFrame
```

There is no DBFS mount involved.

### Two Important Authentication Options

**Option A – Legacy Spark/Hadoop configuration**

A Service Principal is configured directly through Spark/Hadoop settings.

**Option B – Unity Catalog External Location**

The ABFSS path is governed through a UC Storage Credential and External Location.

Option B is appropriate when using Unity Catalog governance, although Databricks generally recommends accessing files through Volumes.

### Option A: Direct ABFSS with Service Principal

**Step 1: Configure authentication**

```
storage = "mystorage"
account = f"{storage}.dfs.core.windows.net"

spark.conf.set(
    f"fs.azure.account.auth.type.{account}",
    "OAuth"
)

spark.conf.set(
    f"fs.azure.account.oauth.provider.type.{account}",
    "org.apache.hadoop.fs.azurebfs.oauth2.ClientCredsTokenProvider"
)

spark.conf.set(
    f"fs.azure.account.oauth2.client.id.{account}",
    "<client-id>"
)

spark.conf.set(
    f"fs.azure.account.oauth2.client.secret.{account}",
    dbutils.secrets.get(
        scope="adls-secret-scope",
        key="client-secret"
    )
)

spark.conf.set(
    f"fs.azure.account.oauth2.client.endpoint.{account}",
    "https://login.microsoftonline.com/<tenant-id>/oauth2/token"
)
```

This is a legacy configuration pattern for compatible classic compute. It is not the preferred approach for new UC-governed production pipelines and may be unavailable on some compute configurations.

**Step 2: Read the file**

```
path = (
    "abfss://raw@mystorage.dfs.core.windows.net/"
    "employees.csv"
)

df = spark.read \
    .option("header", "true") \
    .csv(path)

display(df)
```

**Step 3: Write a Parquet dataset to ADLS**

```
df.write \
    .format("parquet") \
    .mode("overwrite") \
    .save(
        "abfss://processed@mystorage.dfs.core.windows.net/"
        "employees/"
    )
```

The `processed` container must exist, and the identity must have write permissions.

### Option B: Direct ABFSS with Unity Catalog External Location

An administrator first creates:

1. Azure Access Connector with Managed Identity.
2. Unity Catalog Storage Credential.
3. Unity Catalog External Location.

Example external location:

```
CREATE EXTERNAL LOCATION raw_location
URL 'abfss://raw@mystorage.dfs.core.windows.net/'
WITH (STORAGE CREDENTIAL adls_credential);
```

The Storage Credential must already exist and be authorized to access the ADLS path.

An administrator can grant access:

```
GRANT READ FILES
ON EXTERNAL LOCATION raw_location
TO `data_engineers`;
```

A user with the appropriate permissions can then read:

```
df = spark.read \
    .option("header", "true") \
    .csv(
        "abfss://raw@mystorage.dfs.core.windows.net/"
        "incoming/employees.csv"
    )
```

**Important:** This does not require configuring a Service Principal secret inside the notebook.

For an ordinary external-location path, direct access is governed by permissions such as `READ FILES`. If the path is registered as an external Volume or Table, the privileges of that registered object apply.

### Advantages

- No DBFS mount required.
- Can be useful for migrations and existing integrations.
- Supports complete ADLS storage paths.
- Can use Unity Catalog-based authorization.

### Disadvantages

- Long paths can be inconvenient.
- Direct credential configurations require security maintenance.
- Granting broad external-location permissions is less desirable than volume-level permissions.
- Some older authentication techniques are incompatible with newer Databricks compute modes.

**Production usage:** Supported when properly configured. Prefer UC-governed access and use Volumes for routine file operations.

---

## 4. Method 3 – Unity Catalog Volumes (Recommended)

### What is a Unity Catalog Volume?

A Volume is a Unity Catalog object that provides a governed path to store and access files in cloud storage.

Volumes can be used for:

- CSV, JSON, XML, and Parquet files.
- PDF, images, and other unstructured files.
- Raw ingestion files.
- Checkpoints, configuration files, and supporting artifacts.

A Volume is not the same as a Unity Catalog Table.

### Types of Volumes

| Managed Volume                                                           | External Volume                                                |
| ------------------------------------------------------------------------ | -------------------------------------------------------------- |
| Databricks manages the storage location and lifecycle.                   | Points to an existing external storage path.                   |
| Suitable for Databricks-managed files.                                   | Suitable for existing ADLS files.                              |
| Deleting the volume can lead to data deletion subject to recovery rules. | Dropping the volume does not delete the underlying ADLS files. |

For accessing files already stored in ADLS, **External Volume** is commonly used.

### Architecture

```
Azure ADLS Gen2
       |
       | Azure Managed Identity
       |
Azure Databricks Access Connector
       |
       | Referenced by
       |
UC Storage Credential
       |
       | Used by
       |
UC External Location
       |
       | Authorizes storage path
       |
UC External Volume
       |
       | /Volumes/catalog/schema/volume/
       |
Databricks Notebook / Spark Job
```

### Understand the Components

**1. Azure Databricks Access Connector**

- An Azure resource that provides a Managed Identity for accessing storage.
- Avoids manually managing application client secrets.
- Its Managed Identity must have appropriate Azure storage permissions.

**2. Storage Credential**

- A Unity Catalog object that stores a reference to the cloud authentication mechanism.
- Commonly references an Azure Managed Identity through an Access Connector.
- Defines how Databricks authenticates to ADLS.

**3. External Location**

- Combines an ADLS path with a Storage Credential.
- Defines an authorized storage boundary.
- Used when registering external Volumes and Tables.

**4. External Volume**

- A Unity Catalog object referencing an existing ADLS directory.
- Allows file access using `/Volumes/`.
- Supports centralized access control through Unity Catalog.

**Important:** External Location and External Volume are not competing access methods. They generally work together.

### Practical Setup – Step by Step

Assume:

| Property        | Example     |
| --------------- | ----------- |
| Storage Account | `mystorage` |
| ADLS Container  | `raw`       |
| Directory       | `incoming/` |
| Catalog         | `main`      |
| Schema          | `bronze`    |
| Volume          | `raw_files` |

The file already exists:

```
abfss://raw@mystorage.dfs.core.windows.net/incoming/employees.csv
```

#### Step 1: Create an Access Connector in Azure

Navigate to:

`Azure Portal → Access Connector for Azure Databricks → Create`

Choose a system-assigned or user-assigned Managed Identity.

For the Managed Identity, grant appropriate access on the ADLS container or storage account.

Examples:

- Storage Blob Data Reader — read-only access.
- Storage Blob Data Contributor — read/write access.

Other permissions may be required for automated file-event setup and certain networking configurations.

#### Step 2: Create a Storage Credential

In the Databricks workspace:

`Catalog → Connect / Credentials → Create credential`

Select:

- Credential Type: Azure Managed Identity.
- Access Connector ID: Azure resource ID of the Access Connector.
- Credential Name: `adls_credential`.

This step is normally performed by the platform/admin team.

#### Step 3: Create an External Location

```
CREATE EXTERNAL LOCATION raw_location
URL 'abfss://raw@mystorage.dfs.core.windows.net/'
WITH (STORAGE CREDENTIAL adls_credential);
```

Here:

- `raw_location` is the Unity Catalog External Location name.
- The URL points to ADLS.
- `adls_credential` handles cloud authentication.

#### Step 4: Create an External Volume

First, ensure catalog `main` and schema `bronze` exist.

```
CREATE EXTERNAL VOLUME main.bronze.raw_files
LOCATION
'abfss://raw@mystorage.dfs.core.windows.net/incoming/';
```

The volume location must be covered by the External Location.

The creator must have `USE CATALOG`, `USE SCHEMA`, `CREATE VOLUME`, and the applicable `CREATE EXTERNAL VOLUME` privilege.

**Important:** It is generally preferable to create external volumes in dedicated subdirectories rather than at the root of an External Location.

#### Step 5: Grant Permissions to Developers

An administrator or authorized owner grants:

```
GRANT USE CATALOG ON CATALOG main
TO `data_engineers`;

GRANT USE SCHEMA ON SCHEMA main.bronze
TO `data_engineers`;

GRANT READ VOLUME
ON VOLUME main.bronze.raw_files
TO `data_engineers`;
```

For write operations:

```
GRANT WRITE VOLUME
ON VOLUME main.bronze.raw_files
TO `data_engineers`;
```

Write access should be granted only when required.

#### Step 6: Access Files from a Notebook

**List files**

```
display(
    dbutils.fs.ls(
        "/Volumes/main/bronze/raw_files/"
    )
)
```

**Read CSV**

```
df = spark.read \
    .option("header", "true") \
    .csv(
        "/Volumes/main/bronze/raw_files/employees.csv"
    )

display(df)
```

**Read JSON**

```
df = spark.read.json(
    "/Volumes/main/bronze/raw_files/employees.json"
)
```

**Read Parquet**

```
df = spark.read.parquet(
    "/Volumes/main/bronze/raw_files/employees/"
)
```

**Write files into a Volume**

```
df.write \
    .format("parquet") \
    .mode("overwrite") \
    .save(
        "/Volumes/main/bronze/raw_files/processed/"
    )
```

This writes actual files into the external storage location behind the Volume.

### Advantages

- Centralized access control through Unity Catalog.
- No requirement to expose Azure client secrets in notebooks.
- Supports Managed Identity authentication.
- Provides consistent `/Volumes/` paths.
- Works well for modern production data pipelines.
- Useful for raw files, ingestion, checkpoints, and unstructured data.

### Important Limitations

- Requires Unity Catalog and compatible Databricks compute.
- Users need appropriate catalog, schema, and volume privileges.
- A Volume is intended for file access, not for replacing Unity Catalog Tables.
- Network connectivity, ADLS permissions, and Unity Catalog permissions must all be correctly configured.

---

## 5. Real Production Project Example

Suppose you are working on an Azure data engineering project:

**Requirement:** Ingest employee CSV files from ADLS, apply transformations, and store the final data in a Databricks Delta table.

### Architecture

```
Source Systems
      |
      v
Azure Data Factory
      |
      v
ADLS Gen2 (Raw CSV Files)
      |
      v
UC External Volume
      |
      v
Databricks Notebook
      |
      | Read / Transform / Validate
      v
Unity Catalog Delta Table
      |
      v
Silver / Gold Layer
```

### Step 1: Read data through a Volume

```
source_path = (
    "/Volumes/main/bronze/raw_files/employees.csv"
)

df = spark.read \
    .option("header", "true") \
    .option("inferSchema", "true") \
    .csv(source_path)
```

For production, an explicitly defined schema is generally preferable to repeated schema inference.

### Step 2: Apply transformations

```
from pyspark.sql.functions import col

df_clean = (
    df.filter(col("emp_id").isNotNull())
      .dropDuplicates(["emp_id"])
)
```

### Step 3: Write to a Unity Catalog Delta Table

```
df_clean.write \
    .format("delta") \
    .mode("append") \
    .saveAsTable("main.silver.employees")
```

The target schema and table must exist or be creatable by the job identity, and the job must have the relevant permissions.

This example assumes append-only processing. Production pipelines should also account for duplicate batches, schema changes, error handling, and idempotent writes, often using `MERGE` for upsert requirements.

### Important Architectural Point

Use:

- **Volumes:** When accessing raw source files such as CSV, JSON, XML, and PDFs.
- **Unity Catalog Tables:** When reading or writing registered tabular datasets, particularly Delta Lake tables.

Example of reading a Delta Table:

```
df = spark.table("main.silver.employees")
```

This is generally preferable to reading a registered table using its underlying storage path.

---

## 6. Common Errors and Troubleshooting

| Error / Problem              | Possible reason                            | What to check                              |
| ---------------------------- | ------------------------------------------ | ------------------------------------------ |
| `403 Forbidden`              | Missing storage authorization              | Azure RBAC, ADLS ACLs, UC permissions      |
| `401 Unauthorized`           | Authentication problem                     | Expired or incorrect credentials           |
| `PATH_NOT_FOUND`             | Incorrect file path                        | Container, folder, filename                |
| `PERMISSION_DENIED`          | Missing UC privileges                      | `READ VOLUME`, `USE SCHEMA`, `USE CATALOG` |
| Mount fails                  | Deprecated feature or authentication issue | Compute compatibility and credentials      |
| ABFSS authentication failure | Invalid identity configuration             | Tenant ID, Client ID, Managed Identity     |
| Storage connection timeout   | Networking/firewall issue                  | Private endpoints, firewalls, DNS          |

**Troubleshooting sequence:**

1. Verify that the file exists in ADLS.
2. Check the path and container name.
3. Verify Azure identity permissions and storage networking.
4. Verify the Databricks compute configuration.
5. Check Unity Catalog permissions when UC is being used.
6. Inspect the detailed Spark/Databricks error message.

---

## 7. Interview Questions and Answers

**Q1. What are the different ways to access ADLS from Databricks?**

Three common ways are DBFS Mounting, Direct ABFSS access, and Unity Catalog Volumes. For modern production projects, Volumes are recommended for file-based access.

**Q2. What is mounting in Databricks?**

Mounting creates a DBFS alias pointing to ADLS storage, allowing developers to use shorter paths such as `/mnt/raw/`.

**Q3. Does mounting copy ADLS files into Databricks?**

No. It creates a logical reference to the original cloud storage.

**Q4. What is ABFSS?**

ABFSS is the secure Azure Blob File System URI scheme used to access ADLS Gen2 through the Hadoop ABFS connector.

**Q5. What is the difference between an External Location and an External Volume?**

An External Location defines an authorized cloud storage path and its credentials. An External Volume provides governed file access to a directory within that storage location.

**Q6. Why are Volumes preferred over mounting?**

They provide centralized permissions, integrate with Unity Catalog, and support modern Databricks architectures without relying on deprecated DBFS mount functionality.

**Q7. Is a Service Principal required for Unity Catalog Volumes?**

No. Azure Managed Identity through a Databricks Access Connector is commonly preferred. A Storage Credential can reference the Managed Identity.

**Q8. Can we directly access ADLS through an External Location without creating a Volume?**

Yes, with appropriate privileges such as `READ FILES`. However, using Volumes with `READ VOLUME` is generally recommended for file-based access.

**Q9. What is the difference between a Managed Volume and an External Volume?**

A Managed Volume uses Unity Catalog-managed storage and lifecycle. An External Volume references storage managed externally, such as an existing ADLS directory.

**Q10. Should we access Delta tables using Volumes?**

For registered Delta tables, use Unity Catalog table names such as `catalog.schema.table`. Volumes are primarily for file-based access.

---

## 8. Final Revision Summary

| Requirement                                | Preferred approach     |
| ------------------------------------------ | ---------------------- |
| Maintaining an older project using `/mnt/` | Existing DBFS Mount    |
| Reading ADLS using a full URL              | Direct ABFSS           |
| Governed access to raw ADLS files          | UC External Volume     |
| Databricks-managed file storage            | UC Managed Volume      |
| Querying Bronze/Silver/Gold tables         | Unity Catalog Table    |
| New production ingestion pipeline          | UC Volumes + UC Tables |

### Final Interview Answer

"In Azure Databricks, ADLS Gen2 can be accessed through three common approaches: DBFS Mounting, Direct ABFSS paths, and Unity Catalog Volumes.

Earlier projects frequently used DBFS Mounting with Service Principal authentication. Direct ABFSS paths allow access without creating mounts and can use either legacy authentication configuration or Unity Catalog authorization.

For new production projects, we generally prefer Unity Catalog with Managed Identity, Storage Credentials, External Locations, and Volumes. This provides centralized governance, better security, and permission management. We use Volumes for raw files and Unity Catalog Tables for processed Delta datasets."



## **Official Databricks references**

These notes are based on Microsoft Azure Databricks documentation:

- [DBFS Mounting (Legacy)](https://learn.microsoft.com/en-us/azure/databricks/dbfs/mounts?utm_source=chatgpt.com)
- [Unity Catalog Cloud Storage Connection](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-storage/?utm_source=chatgpt.com)
- [Azure Managed Identity Configuration](https://learn.microsoft.com/en-us/azure/databricks/connect/unity-catalog/cloud-
- storage/azure-managed-identities?utm_source=chatgpt.com)
- [Unity Catalog Volumes](https://learn.microsoft.com/en-us/azure/databricks/volumes/?utm_source=chatgpt.com)
- [Create and Manage Volumes](https://learn.microsoft.com/en-us/azure/databricks/volumes/utility-commands?utm_source=chatgpt.com)

**For practical project learning:** Start with Method 3—Unity Catalog External Volumes. Understand Method 1 well enough to maintain legacy projects, and Method 2 well enough to recognize both direct credential configuration and UC-governed ABFSS access.

----------------------
# ##############################################
------------------
---------

# QUESTION: Explain what is service principal, UC Storage Credential, Azure Managed Identity ?

These three concepts are related to **authentication and authorization between Azure Databricks and ADLS Gen2**, but they serve different purposes.

## **1. Service Principal (SP)**

A **Service Principal is an identity created in Microsoft Entra ID (formerly Azure Active Directory) for an application or service**, rather than a human user.

It allows Databricks or another application to authenticate with Azure resources.

- **Created in:** Microsoft Entra ID (typically through App Registration).
- **Authentication:** Commonly uses Client ID + Client Secret (or certificate).
- **Authorization:** Azure RBAC roles, such as Storage Blob Data Reader/Contributor.
- **Used for:** Accessing ADLS from Databricks, ADF, applications, and automation.

**Example:**

```
Client ID     : abc123
Tenant ID     : xyz789
Client Secret : ********
```

Databricks uses these credentials to authenticate as the Service Principal and access ADLS, provided the identity has the necessary permissions.

**Limitation:** Client secrets expire and require secure storage and rotation.

## **2. Azure Managed Identity (MI)**

A **Managed Identity is an Azure-managed identity used by Azure resources to authenticate to other Azure services without manually managing passwords or client secrets.**

Technically, a Managed Identity is backed by a Service Principal managed by Azure.

- **Created in:** Azure Portal as a system-assigned or user-assigned identity.
- **Authentication:** Azure handles credentials and token management automatically.
- **Authorization:** Azure RBAC roles and applicable storage ACLs.
- **Used for:** Secure access from Azure resources to ADLS, Key Vault, and other Azure services.

**Two types:**

| System-assigned              | User-assigned                         |
| ---------------------------- | ------------------------------------- |
| Linked to one Azure resource | Created as a separate Azure resource  |
| Deleted with that resource   | Has an independent lifecycle          |
| Not shared across resources  | Can be assigned to multiple resources |

**Databricks example:**

An Azure Databricks Access Connector uses a Managed Identity that has permission to access ADLS.

**Advantage:** No client secret needs to be stored or rotated by developers.

## **3. Unity Catalog Storage Credential**

A **Storage Credential is an object in Databricks Unity Catalog that represents the authentication mechanism used to access cloud storage.**

It is not itself an Azure identity.

- **Created in:** Databricks Unity Catalog.
- **Authentication:** References an Azure Managed Identity or supported Service Principal credentials.
- **Purpose:** Allows Unity Catalog to authenticate to ADLS securely.
- **Used by:** Unity Catalog External Locations.

**Example:**

```
Storage Credential: adls_credential
           |
           v
Azure Managed Identity
           |
           v
ADLS Gen2
```

An External Location associates the Storage Credential with a particular ADLS storage path.

## **4. How all three work together**

**Databricks Notebook**

**Unity Catalog External Volume**

File access through /Volumes/

**External Location**

ADLS path + Storage Credential

**UC Storage Credential**

References the Managed Identity

**Azure Databricks Access Connector**

Provides the Managed Identity

**ADLS Gen2**

Azure RBAC / ACL authorization

### **5. Quick comparison for interviews**

| Feature                            | Service Principal                          | Managed Identity                      | UC Storage Credential              |
| ---------------------------------- | ------------------------------------------ | ------------------------------------- | ---------------------------------- |
| What is it?                        | Application identity                       | Azure-managed application identity    | Databricks UC object               |
| Created in                         | Microsoft Entra ID                         | Azure                                 | Databricks Unity Catalog           |
| Client secret required?            | Often, but certificates are also supported | No                                    | No when using Managed Identity     |
| Main purpose                       | Authenticate an application                | Authenticate without managing secrets | Define cloud authentication for UC |
| Preferred for new UC + ADLS setup? | Legacy/alternative                         | Yes                                   | Yes, referencing MI                |

**Interview takeaway:**

A **Service Principal** is an application identity that commonly authenticates using client credentials. A **Managed Identity** is an Azure-managed identity that eliminates manual credential management. A **UC Storage Credential** is a Databricks object that references an Azure identity, preferably a Managed Identity, to provide authenticated access to ADLS.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+2



The key distinction is that **Service Principal and Managed Identity are Azure identities, whereas Storage Credential is a Unity Catalog configuration object.**
