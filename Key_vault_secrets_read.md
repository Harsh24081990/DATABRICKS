## QUE: syntax to read secrete hashicorp or AKV secretes via databricks secrete scope ?

In Azure Databricks, you can use `dbutils.secrets.get()` to read secrets from a Databricks Secret Scope.

The syntax is the same whether the secret was copied from HashiCorp Vault or is stored in Azure Key Vault (AKV).

## **1. Read Azure Key Vault secrets**

If your Databricks Secret Scope is backed by Azure Key Vault:

```
username = dbutils.secrets.get(    scope="akv-secret-scope",    key="oracle-username")password = dbutils.secrets.get(    scope="akv-secret-scope",    key="oracle-password")
```

Here:

- `scope` = Databricks Secret Scope name.
- `key` = Secret name in Azure Key Vault.

## **2. Read HashiCorp Vault secrets**

If HashiCorp secrets have been synchronized or copied into a Databricks-backed Secret Scope:

```
username = dbutils.secrets.get(    scope="hashicorp-secret-scope",    key="oracle-username")password = dbutils.secrets.get(    scope="hashicorp-secret-scope",    key="oracle-password")
```

**Important:** Databricks does not natively support a HashiCorp Vault-backed Secret Scope. The above code works only when the secrets have already been copied or synchronized into Databricks.

## **3. List all Secret Scopes and secret keys**

```
# List all secret scopesdbutils.secrets.listScopes()# List secret names within a scope (not their values)dbutils.secrets.list("akv-secret-scope")
```

## **4. Use the secrets to connect to Oracle EDW**

```
oracle_user = dbutils.secrets.get(    scope="akv-secret-scope",    key="oracle-username")oracle_password = dbutils.secrets.get(    scope="akv-secret-scope",    key="oracle-password")df = spark.read.format("jdbc") \    .option("url", "jdbc:oracle:thin:@//server:1521/service_name") \    .option("dbtable", "EDW_SCHEMA.EMPLOYEE") \    .option("user", oracle_user) \    .option("password", oracle_password) \    .option("driver", "oracle.jdbc.OracleDriver") \    .load()display(df)
```

### **Key difference to remember**

| Secret source                                | Can `dbutils.secrets.get()` access it? |
| -------------------------------------------- | -------------------------------------- |
| Azure Key Vault                              | Yes, through an AKV-backed scope       |
| Databricks-managed secrets                   | Yes, through a Databricks-backed scope |
| HashiCorp Vault directly                     | No, requires a separate integration    |
| HashiCorp secrets copied to Databricks scope | Yes                                    |

Databricks officially supports Databricks-backed and Azure Key Vault-backed workspace scopes.&#x20;

[image](https://www.google.com/s2/favicons?domain=https://learn.microsoft.com\&sz=32)

Microsoft Learn+1



**Note:** Never print passwords or secret values in notebook output, even though Databricks attempts to redact them.
