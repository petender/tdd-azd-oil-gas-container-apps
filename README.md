# Oil and Gas Operations on Azure Container Apps

A secure .NET 10 operations demo that presents fictional well, production, and maintenance data. The application
runs on Azure Container Apps and uses managed identity, private access to Azure Key Vault and Azure Container
Registry, and Azure Monitor observability.

![Contoso Field Operations homepage](./demoguide/images/homepage.png)

## Architecture

The template deploys an external Azure Container Apps environment connected to a virtual network. Dedicated private
endpoints and private DNS zones protect Key Vault and Container Registry traffic. A user-assigned managed identity
pulls the application image and reads the optional demo banner secret without credentials in source control.

## Azure Resources

- Azure Container Apps with a Consumption workload profile
- Azure Container Registry Premium
- Azure Key Vault Standard
- Virtual network, private endpoints, and private DNS zones
- User-assigned managed identity and scoped role assignments
- Log Analytics, Application Insights, an action group, and a metric alert

## Prerequisites

- An Azure subscription with permission to create resources and role assignments
- [Azure Developer CLI](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)
- Docker-compatible container build tooling

## Deploy

The remote Container Registry build uses temporary bootstrap access. The commands below disable public registry
access again after deployment.

```powershell
az login
azd auth login
azd env new <environment-name>
azd env set AZURE_LOCATION swedencentral
azd env set ACR_REMOTE_BUILD_BOOTSTRAP true
azd up

$registryName = azd env get-value AZURE_CONTAINER_REGISTRY_NAME
$resourceGroup = azd env get-value AZURE_RESOURCE_GROUP
azd env set ACR_REMOTE_BUILD_BOOTSTRAP false
az acr update `
  --name $registryName `
  --resource-group $resourceGroup `
  --public-network-enabled false `
  --default-action Deny `
  --allow-exports false
```

To set the optional demo banner without storing its value, expose it only to the `azd` process:

```powershell
$env:DEMO_SECRET_VALUE = Read-Host -MaskInput "Demo banner"
azd up
Remove-Item Env:DEMO_SECRET_VALUE
```

Set `AZURE_ALERT_EMAIL` in the same process when email alert delivery is required. The action group and metric alert
are deployed without an email receiver when the variable is unset.

## Validate

```powershell
$resourceGroup = azd env get-value AZURE_RESOURCE_GROUP
$appName = azd env get-value AZURE_CONTAINER_APP_NAME
$appUrl = azd env get-value webEndpoint

az containerapp revision list --name $appName --resource-group $resourceGroup --output table
az network private-endpoint list --resource-group $resourceGroup --output table
Invoke-WebRequest $appUrl
Invoke-WebRequest "$appUrl/health/live"
Invoke-WebRequest "$appUrl/health/ready"
```

## Demo Guide

Use the [demo guide](./demoguide/demoguide.md) for a structured walkthrough of the application, managed identity,
private endpoints, revision health, and monitoring.

## Clean Up

```powershell
azd down --force --purge
```

All application records and company names are fictional and intended only for training and demonstration.
