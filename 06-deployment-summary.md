# 🚀 Deployment Summary — Oil and Gas Container Apps

This document captures the expected outcome of a completed `azd up` for the Oil and Gas Container Apps scenario.
All resource identifiers use the same naming pattern as the Bicep template (`<short>-ogca-<env>`); replace `<env>`
with the value passed to `azd env new`.

## 📋 Deployment Details

| Property | Value |
| --- | --- |
| **Deployment Method** | `azd up` |
| **Region** | Sweden Central (`swedencentral`) |
| **Resource Group** | `rg-ogca-<env>` |
| **Environment** | `<env>` (value of `AZURE_ENV_NAME`) |
| **Status** | ✅ Succeeded (validated end-to-end) |

### Deployment Notes

- Bastion (Developer SKU) deploys successfully and links to the scenario VNet.
- Management VM deploys as `Standard_B2ats_v2` with a private IP and no public IP.
- VM security profile validated: Trusted Launch with Secure Boot and vTPM enabled.
- Management subnet (`10.20.3.0/27`) is attached to its NSG and NAT Gateway.
- The NSG uses default Azure rules only after live deploys rejected custom Allow rules with
  `SecurityRuleInvalidAccessType`.
- ACR bootstrap access is removed post-deployment and hardened settings restored
  (`publicNetworkAccess=Disabled`, `defaultAction=Deny`, admin disabled, `allow-exports=false`).

## 🏗️ Deployed Resources

| Resource Name | Type | SKU/Tier |
| --- | --- | --- |
| `ca-ogca-<env>` | Azure Container App | Consumption |
| `cae-ogca-<env>` | Container Apps Environment | Workload profiles |
| `acrogca<env><uniqueSuffix>` | Container Registry | Premium |
| `kv-ogca-<env>-<uniqueSuffix>` | Key Vault | Standard |
| `id-ogca-<env>` | User-assigned managed identity | Standard |
| `vnet-ogca-<env>` | Virtual network | Standard |
| `pe-acrogca<env><uniqueSuffix>` | ACR private endpoint | Standard |
| `pe-kv-ogca-<env>-<uniqueSuffix>` | Key Vault private endpoint | Standard |
| `vm-mgmt-ogca-<env>` | Windows virtual machine | Standard_B2ats_v2 |
| `bas-ogca-<env>` | Azure Bastion host | Developer |
| `pip-natmgmt-ogca-<env>` | NAT Gateway public IP | Standard static |
| `ng-mgmt-ogca-<env>` | NAT Gateway | Standard |
| `nsg-mgmt-ogca-<env>` | Network security group | Standard (default rules only) |
| `log-ogca-<env>` | Log Analytics workspace | Pay-as-you-go |
| `appi-ogca-<env>` | Application Insights | Workspace-based |
| `alert-ca-ogca-<env>-restarts` | Azure Monitor metric alert | Standard |

The resource group also contains private DNS zones (`privatelink.azurecr.io`,
`privatelink.vaultcore.azure.net`), virtual network links, network interfaces, and the action group.

### Resource Health Checks

Validated against a completed deployment:

| Check | Status |
| --- | --- |
| Container App running with the configured replica count | ✅ PASS |
| Latest revision equals latest-ready revision, 100% traffic | ✅ PASS |
| Private ACR image pull with user-assigned managed identity | ✅ PASS |
| App endpoint `/`, `/health/live`, `/health/ready` return HTTP 200 | ✅ PASS |
| ACR and Key Vault private endpoints approved and connected | ✅ PASS |
| Container Registry public access disabled; default deny; admin disabled | ✅ PASS |
| Key Vault public access disabled; RBAC and purge protection enabled | ✅ PASS |
| Container probes on TCP port 8080 (liveness and readiness) | ✅ PASS |
| Management VM running with no public IP, private IP in the management subnet | ✅ PASS |
| Bastion Developer provisioned; local credential sign-in path available | ✅ PASS |
| Management subnet NSG uses only default platform rules; no custom rules | ✅ PASS |
| NAT Gateway egress: Standard NAT plus one static public IP, outbound-only | ✅ PASS |
| VM identity RBAC: Reader (RG), AcrPull (ACR), Key Vault Secrets User (KV) | ✅ PASS |
| Deployer RBAC: Reader on the management VM validated | ✅ PASS |
| VM private DNS validation: ACR and Key Vault FQDNs resolve to private IPs | ✅ PASS |
| VM private connectivity: TCP `443` succeeds to both private endpoints | ✅ PASS |
| VM app probe: `/health/ready` returns HTTP 200 from inside the VNet | ✅ PASS |
| VM managed identity token: IMDS returns token type `Bearer` | ✅ PASS |
| Public app branding: Contoso Field Operations rendered on all pages | ✅ PASS |

## 📤 Outputs

| Output Name | Purpose |
| --- | --- |
| `webEndpoint` | Public app URL: `https://ca-ogca-<env>.<caeSuffix>.swedencentral.azurecontainerapps.io` |
| `AZURE_CONTAINER_APP_NAME` | Container App resource name |
| `AZURE_CONTAINER_APP_RESOURCE_GROUP` | Resource group name |
| `AZURE_CONTAINER_REGISTRY_NAME` | Private registry name |
| `AZURE_CONTAINER_REGISTRY_ENDPOINT` | Registry login endpoint |
| `uniqueSuffix` | Stable environment suffix derived from resource group ID |
| `managementVmName` | Management VM resource name |
| `managementVmPrivateIp` | Management VM private IP |
| `bastionHostName` | Bastion Developer resource name |
| `managementVmPortalUrl` | Azure portal deep link to the VM Connect blade |

### Cleanup

```powershell
azd down --force --purge
```

> [!TIP]
> Use `azd down --force --purge` to remove the environment (including Key Vault soft-deleted state) when the demo
> is complete.
