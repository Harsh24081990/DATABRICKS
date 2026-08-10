{
 "cells": [
  {
   "cell_type": "code",
   "execution_count": 0,
   "metadata": {
    "application/vnd.databricks.v1+cell": {
     "cellMetadata": {},
     "inputWidgets": {},
     "nuid": "5f4e5198-6676-4458-bad8-3c74829d52cf",
     "showTitle": false,
     "tableResultSettingsMap": {},
     "title": ""
    }
   },
   "outputs": [],
   "source": [
    "## Connecting Databricks to GitHub Repos\n",
    "\n",
    "### Method 1: Using Personal Access Token (PAT)\n",
    "\n",
    "1. **Generate a GitHub PAT:**\n",
    "   - Go to GitHub > Settings > Developer settings > Personal access tokens.\n",
    "   - Click \"Generate new token\", select scopes (e.g., `repo`), and copy the token.\n",
    "\n",
    "2. **Configure Databricks:**\n",
    "   - In Databricks, go to User Settings > Git Integration.\n",
    "   - Select \"GitHub\" as provider.\n",
    "   - Paste your PAT in the \"Git token\" field.\n",
    "   - Click \"Save\".\n",
    "\n",
    "3. **Use Git features in Databricks:**\n",
    "   - You can now clone, pull, and push notebooks to GitHub from Databricks.\n",
    "\n",
    "---\n",
    "\n",
    "### Method 2: Using OAuth\n",
    "\n",
    "1. **Initiate OAuth Connection:**\n",
    "   - In Databricks, go to User Settings > Git Integration.\n",
    "   - Select \"GitHub\" as provider.\n",
    "   - Click \"Sign in with GitHub\".\n",
    "\n",
    "2. **Authorize Databricks:**\n",
    "   - You will be redirected to GitHub.\n",
    "   - Authorize Databricks to access your GitHub account.\n",
    "\n",
    "3. **Complete Setup:**\n",
    "   - After authorization, Databricks will be connected to your GitHub account via OAuth.\n",
    "   - You can now use Git features in Databricks.\n",
    "\n",
    "---"
   ]
  },
  {
   "cell_type": "code",
   "execution_count": 0,
   "metadata": {
    "application/vnd.databricks.v1+cell": {
     "cellMetadata": {},
     "inputWidgets": {},
     "nuid": "cd5c7f32-3a4a-4c08-b226-f66ac1e10f9e",
     "showTitle": false,
     "tableResultSettingsMap": {},
     "title": ""
    }
   },
   "outputs": [],
   "source": [
    "### Opening a GitHub Repo File in Databricks\n",
    "\n",
    "###### You can now create Git folders (previously Repos) outside the Repos folder for simplified UI and organization. Go to home folder and create Git folder. Give the github repo URL here create the folder. Now that git folder is equivalent to your github repo. we can create/modify files in that folder and then commit to the selected GIT branch. Then Raise a PR in github to merge those changes in desired branch. "
   ]
  }
 ],
 "metadata": {
  "application/vnd.databricks.v1+notebook": {
   "computePreferences": null,
   "dashboards": [],
   "environmentMetadata": {
    "base_environment": "",
    "environment_version": "5"
   },
   "inputWidgetPreferences": null,
   "language": "python",
   "notebookMetadata": {
    "pythonIndentUnit": 4
   },
   "notebookName": "connect_databricks_with_github.md",
   "widgets": {}
  },
  "language_info": {
   "name": "python"
  }
 },
 "nbformat": 4,
 "nbformat_minor": 0
}
