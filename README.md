# Oil and Gas Operations on Azure Container Apps

A .NET 10 operations demo that presents fictional well, production, and maintenance data. The application
runs on Azure Container Apps and uses managed identity, private access to Azure Key Vault and Azure Container
Registry, and Azure Monitor observability. The application ingress is public and unauthenticated; use fictional
data only and do not treat this configuration as production-ready.

![Contoso Field Operations homepage](./demoguide/images/homepage.png)

## Architecture

The template deploys an external Azure Container Apps environment connected to a virtual network. Dedicated private
endpoints and private DNS zones protect Key Vault and Container Registry traffic. A user-assigned managed identity
pulls the application image and reads the optional demo banner secret without credentials in source control. A
separate management subnet hosts a Windows jump host reachable through Azure Bastion Developer, with outbound
traffic egressing through a NAT Gateway.

## Azure Resources

- Azure Container Apps with a Consumption workload profile
- Azure Container Registry Premium
- Azure Key Vault Standard
- Virtual network, private endpoints, and private DNS zones
- Management subnet with a Windows management VM (Standard_B2ats_v2, Trusted Launch), Azure Bastion Developer,
  a NAT Gateway with a single Standard static public IP, and a network security group using the built-in
  default rules only
- User-assigned managed identity and scoped role assignments
- Log Analytics, Application Insights, an action group, and a metric alert

## Prerequisites

- An Azure subscription with permission to create resources and role assignments
- [Azure Developer CLI](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd)
- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli)
- [PowerShell 7+](https://learn.microsoft.com/powershell/scripting/install/installing-powershell)
  for the cross-platform Docker preflight hook
- Docker-compatible container build tooling

Before `azd up`, provide a strong password for the management VM local administrator via
`MANAGEMENT_VM_ADMIN_PASSWORD`. The Bicep parameter build fails immediately if the value is missing, so nothing is
committed with a default. Set it only for the current shell so it is not persisted:

```powershell
$env:MANAGEMENT_VM_ADMIN_PASSWORD = Read-Host -MaskInput "Management VM admin password"
```

Optionally override the local admin username by setting `MANAGEMENT_VM_ADMIN_USERNAME` (default `azureadmin`;
avoid reserved names such as `administrator`, `admin`, or `root`).

An `azd` root `preup` hook (`scripts/Ensure-Docker.ps1`) verifies the Docker CLI and engine on Windows, macOS, and
Linux before provisioning. If the engine is not responding it attempts a non-interactive, platform-appropriate
startup and waits up to two minutes for readiness. The script never installs Docker, never requests elevation,
and never prompts. A matching service `prebuild` hook guards direct `azd deploy` invocations.

## Deploy

The remote Container Registry build uses temporary public bootstrap access. The commands below disable public
registry access again after deployment. **Run the cleanup even if `azd up` fails or is interrupted.** If the
resource names are unavailable, find the registry in the Azure portal and disable its public access there.
Verify that public access is disabled; a failed cleanup leaves the registry publicly reachable.

```powershell
az login
azd auth login
azd env new <environment-name>
azd env set AZURE_LOCATION swedencentral
azd env set ACR_REMOTE_BUILD_BOOTSTRAP true
$env:MANAGEMENT_VM_ADMIN_PASSWORD = Read-Host -MaskInput "Management VM admin password"
# Optional: set this before azd up to create the demo banner secret.
# $env:DEMO_SECRET_VALUE = Read-Host -MaskInput "Demo banner"
azd up
$deploymentExitCode = $LASTEXITCODE
Remove-Item Env:MANAGEMENT_VM_ADMIN_PASSWORD
Remove-Item Env:DEMO_SECRET_VALUE -ErrorAction SilentlyContinue

# Run this cleanup even if azd up failed.
$registryName = azd env get-value AZURE_CONTAINER_REGISTRY_NAME
$resourceGroup = azd env get-value AZURE_RESOURCE_GROUP
azd env set ACR_REMOTE_BUILD_BOOTSTRAP false
az acr update `
  --name $registryName `
  --resource-group $resourceGroup `
  --public-network-enabled false `
  --default-action Deny `
  --allow-exports false
if ($LASTEXITCODE -ne 0) { throw "Registry lockdown failed. Disable public access in the portal immediately." }
if ($deploymentExitCode -ne 0) { throw "azd up failed; check its output before retrying." }
```

For a subsequent remote build, temporarily enable bootstrap access again and repeat the cleanup. Every
`azd up` also needs the management VM password supplied again. Do not persist either password or banner in
the azd environment.

Set `AZURE_ALERT_EMAIL` in the same process when email alert delivery is required. The action group and metric alert
are deployed without an email receiver when the variable is unset.

## Manage the deployment

A Windows Server 2025 management VM (`Standard_B2ats_v2`) is deployed inside the private VNet and reachable
through Azure Bastion Developer. The VM has no public IP; outbound access uses the NAT Gateway. The VM's
system-assigned managed identity is granted `Reader` at the resource group and `AcrPull` on ACR plus
`Key Vault Secrets User` on Key Vault so validation scripts can enumerate resources and reach the private
endpoints.

Connect using the Azure portal after `azd up` completes:

1. Open the resource group in the [Azure portal](https://portal.azure.com/).
2. Select the management VM (name starts with `vm-mgmt-`).
3. Choose **Connect > Bastion** and sign in with the local username and the `MANAGEMENT_VM_ADMIN_PASSWORD` value.

Bastion Developer is browser-based, supports one session at a time, and does not support Microsoft Entra RDP
sign-in — the local Windows password is required. See
[04-management-vm-implementation.md](./04-management-vm-implementation.md) for the full architecture, module
versions, RBAC scopes, and the reasoning behind the NSG and VM SKU choices.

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
