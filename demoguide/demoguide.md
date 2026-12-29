# Demo Guide - Oil and Gas Operations on Azure Container Apps

This guide demonstrates an observable .NET operations application using fictional Contoso data. Its public,
unauthenticated application ingress is intended for demonstration, not production.

## Prepare the Demo

Run these commands from the repository root after `azd up` completes:

```powershell
$resourceGroup = azd env get-value AZURE_RESOURCE_GROUP
$appName = azd env get-value AZURE_CONTAINER_APP_NAME
$registryName = azd env get-value AZURE_CONTAINER_REGISTRY_NAME
$keyVaultName = az resource list --resource-group $resourceGroup `
  --resource-type Microsoft.KeyVault/vaults --query "[0].name" --output tsv
$appUrl = azd env get-value webEndpoint

az group show --name $resourceGroup --output table
az containerapp revision list --name $appName --resource-group $resourceGroup --output table
Invoke-WebRequest $appUrl
Invoke-WebRequest "$appUrl/health/live"
Invoke-WebRequest "$appUrl/health/ready"
```

## Resources to Show

- Azure Container App and its workload-profiles environment
- Premium Azure Container Registry with public access disabled
- Azure Key Vault with RBAC and public access disabled
- User-assigned managed identity for image pull and secret read
- Virtual network with separate Container Apps and private endpoint subnets
- Private endpoints and private DNS zones for Container Registry and Key Vault
- Log Analytics workspace, Application Insights, action group, and restart alert

## Application Walkthrough

### Operations Dashboard

Open `$appUrl`. Explain that the dashboard provides a read-only view of synthetic operational data and has no
dependency on production systems.

![Contoso Field Operations homepage](./images/homepage.png)

### Wells

Open `$appUrl/Wells` and then select a well. Discuss asset status, field location, depth, and the relationship between
well details and operational decisions.

![Fictional wells list](./images/wells-list.png)

![Fictional well details](./images/well-details.png)

### Production Readings

Open `$appUrl/ProductionReadings`. Show the deterministic oil, gas, water, pressure, and temperature readings used
for the training scenario.

![Synthetic production readings](./images/production-list.png)

### Maintenance Work Orders

Open `$appUrl/MaintenanceWorkOrders`. Discuss how priority, due date, and status provide a concise maintenance
backlog view.

![Fictional maintenance work orders](./images/maintenance-list.png)

## Security Walkthrough

### Managed Identity and Key Vault

Show the Container App identity assignment and verify the Key Vault network and authorization settings:

```powershell
az containerapp show `
  --name $appName `
  --resource-group $resourceGroup `
  --query identity.userAssignedIdentities

az keyvault show `
  --name $keyVaultName `
  --query "{publicNetworkAccess:properties.publicNetworkAccess,rbac:properties.enableRbacAuthorization}"
```

Explain that the app receives a managed identity token and reaches Key Vault through private DNS and a private
endpoint. No secret value is stored in the repository or container image.

### Private Registry and Private Endpoints

```powershell
az acr show `
  --name $registryName `
  --resource-group $resourceGroup `
  --query "{publicNetworkAccess:publicNetworkAccess,adminUserEnabled:adminUserEnabled}"

az network private-endpoint list `
  --resource-group $resourceGroup `
  --query "[].{name:name,state:provisioningState}" `
  --output table
```

Explain that the runtime identity pulls a known image from the private registry and that both dependency paths use
Private Link.

### Management VM and Bastion Developer

Show that the private management path exists without exposing RDP publicly. The VM has no public IP, egresses
through NAT Gateway, and is only reachable through Azure Bastion Developer with local Windows credentials
(Microsoft Entra RDP sign-in is not supported on the Developer SKU).

```powershell
$vmName = azd env get-value managementVmName
$bastionName = azd env get-value bastionHostName

az vm show `
  --resource-group $resourceGroup `
  --name $vmName `
  --query "{privateIp:privateIps,power:powerState,secureBoot:securityProfile.uefiSettings.secureBootEnabled,vTpm:securityProfile.uefiSettings.vTpmEnabled}" `
  -d -o json

az network bastion show `
  --resource-group $resourceGroup `
  --name $bastionName `
  --query "{sku:sku.name,state:provisioningState}" `
  -o json
```

Expected result: the VM is `running`, has a private IP inside the management subnet, and Bastion is `Succeeded`
on the `Developer` SKU. From the Azure portal, choose **Connect > Bastion** on the VM to open a browser RDP
session using the `MANAGEMENT_VM_ADMIN_PASSWORD` value supplied at deployment time.

## Reliability and Monitoring

Show the active revision, traffic assignment, health probes, Application Insights, and the restart alert:

```powershell
$revisionQuery = @"
{
  latestRevision: properties.latestRevisionName,
  readyRevision: properties.latestReadyRevisionName,
  traffic: properties.configuration.ingress.traffic
}
"@

az containerapp show `
  --name $appName `
  --resource-group $resourceGroup `
  --query $revisionQuery
```

The expected result is one healthy active revision receiving all traffic. Use Application Insights to show request,
dependency, exception, and trace telemetry generated during the application walkthrough.

## Contingencies

- For an application error, inspect Container App console and system logs, then validate `/health/live` and
  `/health/ready`.
- For a readiness failure, verify Key Vault role assignment, private endpoint approval, and private DNS resolution.
- For an image pull failure, verify the runtime identity's registry role and the Container Registry private endpoint.
- When Azure Portal access is limited, use the Azure CLI checks in this guide.

## Clean Up

```powershell
azd down --force --purge
```

All names and records shown in the application screenshots are fictional.
