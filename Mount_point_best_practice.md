## ✅ Step 1: Register App in **Entra ID** → This gives us a Service Principal (SP)
[ Note : A Service Principal is the instance of that app created in specific tenant (directory) ]

#### 1. Register App:-
- Go to **Microsoft Entra ID** → **App registrations** → Click **+ New registration**
- → Give it a name (e.g., `databricks_sp_app`) → Click **Register**

#### 2. Create Client secret (secret value for app/SP):-
- Go to `databricks_sp_app` → **Certificates & secrets** → Click **New client secret**
- Save the **secret value** generated in a notepad. 
   
#### 3. Note down the following:-
   - **Application (client) ID** [username] --> This is the unique identifier for your registered app / Service Principal.
   - **Directory (tenant) ID** [directory]--> This is the unique identifier of your Microsoft Entra ID.
   - **Secret value (Client secret)** [password]--> This is the password created for the registered app / Service Principal.

---

## ✅ Step 2: **Assign required Storage Role to App / SP** (In IAM of storage account)
[Assign required Permissions to App or service principal (via IAM) to be able to access ADLS]

1. Go to your **Azure Data Lake Storage** account in the portal.
2. Navigate to **Access Control (IAM)** → **Add role assignment**. Give below details:-
   - **Role**: Choose `Storage Blob Data Reader` OR `Storage Blob Data Contributor`
   - **Scope**: Choose **Storage account level** (Recommended) OR specific **container level** (if restrictive access needed)
   - **Assign access to**: **User, group, or service principal**
   - Search & select our SP: `databricks_sp_app`
3. Save

---

## ✅ Step 3: **Setup Azure Key Vault**

### 🔹 **1. Add Secrets to Azure Key Vault**
- Go to your **Key Vault** → **Secrets** → click on **+ Generate/Import** to create new secrets. 
   - `client-id` → paste **Application (Client) ID**
   - `tenant-id` → paste **Directory (Tenant) ID**
   - `client-secret` → paste the **secret value**
   - `storage-account-name` → (optional) save your ADLS account name

**Make note of following Key vault properties**
- Key Vault DNS Name (Vault URI)
https://<your-keyvault-name>.vault.azure.net/ : This tells Databricks where the Key Vault is.
- Key Vault Resource ID


### 🔹 **2. Give Databricks workspace, Access to Azure Key Vault** (For this we can use either "Access Policy" or "IAM" in Key vault)
- **Option 1** : **Using Key vault Access Policy**
	- Go to your Key Vault → **Access Policies**
   	- Click on + Add → **Access Policy**
	- Select **Secret Permissions**: **`Get`**
	- **Assign principal**: Search and select your Databricks Workspace's Managed Identity (Ex. my-databricks-ws-name)
	- Click **Save**
   
 - **Option 2** : **Using Key vault Access Control (IAM)**
	- Go to the Key Vault → **Access control (IAM)**.
	- Click on + Add → **Add role assignment**.
	- Choose:
		○ **Role**: **`Key Vault Secrets User`**
		○ **Assign access to**: User, group, or managed identity
		○ Then select member: Choose your Databricks workspace managed Identity, ADF, or user identity
		- Click Save.

##### NOTE : 
- We register the Databricks app in Entra ID to access ADLS securely.
- We give our Databricks workspace, access to Azure Key Vault, so it can retrieve that app's credentials in a secure, automated way.
- Access Policy is a legacy permission model. IAM (RBAC) is the recommended way.
---

## ✅ Step 4: **Create Secret Scope in Databricks**
- You create a secret scope in Databricks using the UI: In Azure databricks URL, at the end type --> #secreats/createScope.
- Give below details:- 

	- Scope name: e.g., my_databricks_secret_scope
	- Backed by: Azure Key Vault
	- Provide **`DNS name`** (Vault URI) and Vault **`Resource ID`** at the time of scope creation.

 ![image](https://github.com/user-attachments/assets/88de3d40-d81c-4f46-8e7c-49cfe166a832)


#### Now, Databricks can securely access secrets stored in Azure Key Vault. In the notebook, you just use:
```
dbutils.secrets.get(scope="my_databricks_secret_scope", key="client-id")
```
---

## ✅ Step 5: **Create ADLS Mount Point in Databricks Notebook** to be able to access ADLS from databricks notebook**

```
configs = {
  "fs.azure.account.auth.type": "OAuth",
  "fs.azure.account.oauth.provider.type": "org.apache.hadoop.fs.azurebfs.oauth2.ClientCredsTokenProvider",
  "fs.azure.account.oauth2.client.id": dbutils.secrets.get(scope="my_databricks_secret_scope", key="client-id"),
  "fs.azure.account.oauth2.client.secret": dbutils.secrets.get(scope="my_databricks_secret_scope", key="client-secret"),
  "fs.azure.account.oauth2.client.endpoint": "https://login.microsoftonline.com/<tenant-id>/oauth2/token"
}

dbutils.fs.mount(
  source = "abfss://<container-name>@<storage-account-name>.dfs.core.windows.net/",
  mount_point = "/mnt/<your-mount-name>",
  extra_configs = configs
)
```
> Replace `<container-name>`, `<storage-account-name>`, and `<your-mount-name>` accordingly.
-------------

### ✅ Now You Can:

- Access data via: `/mnt/myadlsmount`
- Rotate secrets via Key Vault without touching Databricks
- Stay compliant with enterprise-grade security

Ex. 
list all the files in ADLS location:-
```
dbutils.fs.ls("/mnt/<your-mount-name>")
```
Read a CSV/Parquet/JSON File present at ADLS Using Spark
```
df = spark.read.parquet("/mnt/<your-mount-name>/sales/data.parquet")
df.printSchema()
df.show()
```

---------------------------

# HASHICORP

HashiCorp is a company that provides tools for infrastructure automation, cloud security, and secrets management.
HashiCorp Vault, which is similar to Azure Key Vault. Both are used to securely store and manage sensitive information such as passwords, API keys, database credentials, and secrets.
Whils AKV is limited to azure cloud , Hashicorp supports Multi-cloud (Azure, AWS, GCP) and on-premises.

In Humana project, Hashicorp vault is used for saving and fetching all the secret values to connect databricks with on-premises or any other secrets. we need to provide following values in notebook:-we provide these values through config file. 
- hashicorp_url
- hashicorp_appname
- hashicorp_appfloder
- hashicorp_namespace

Along with these we give below databricks secret scop values.
- Adb_secret_scope_name
- Adb_Secret_scope_key_appid
- Adb_Secret_scope_key_secret
- Adb_Secret_scope_key_tanent_id

--------------

## Summary: 
Ex. While connecting on-premises server from databricks notebook, 
All the EDW secrete values (edw_servername, edw_database_name, edw_account_name, edw_port, edw_driver) are kept in **AKV or in the Hashicorp vault**. 
Then these values are access by the databricks at runtime via '**Databricks Secret Scope**'

---------

### onprem to databricks table load

https://github.com/Harsh24081990/DATABRICKS_pub/blob/main/oracle_to_databricks_table_load.md

------------

