# Management VM and Azure Bastion Developer — Implementation Notes

> This document describes the management-plane add-on for the Oil and Gas Container Apps scenario.
> It complements the existing infrastructure and deployment artifacts.

## Purpose

A small Windows Server 2025 VM in the same virtual network is used to:

- Validate the private ACR image pull and Key Vault Private Link paths from inside the VNet.
- Reach the Container App fully qualified domain name over its private DNS records.
- Provide an operator-friendly jump host reachable through Azure Bastion Developer without exposing RDP
  to the public internet.

## Architecture

| Component | Details |
| --- | --- |
| Virtual network | `vnet-ogca-<env>` (`10.20.0.0/20`) |
| Management subnet | `snet-management-<env>` (`10.20.3.0/27`) |
| Egress | NAT Gateway `ng-mgmt-ogca-<env>` bound to a single Standard Static Public IP |
| Inbound RDP | Azure Bastion Developer (shared platform, no public IP on VM or subnet) |
| NSG | `nsg-mgmt-ogca-<env>` on the management subnet; built-in default rules only (no custom rules) |
| Compute | `Standard_B2ats_v2` Windows Server 2025 Datacenter Azure Edition Gen2 with Trusted Launch |
| Identity | System-assigned managed identity granted least-privilege data-plane access |

The VM has no public IP address. All outbound internet traffic egresses through the NAT Gateway, giving a
predictable single source IP for auditing and firewall allow-listing. Private endpoints for Key Vault
and Azure Container Registry remain the only ingress path for those services.

## Bastion Developer constraints

Azure Bastion Developer is officially supported in Sweden Central. Because the SKU uses shared
infrastructure, several standard Bastion features do not apply:

- **No `AzureBastionSubnet`** is required or created for the scenario.
- **No public IP is attached to the Bastion resource.**
- **Microsoft Entra RDP sign-in is not supported.** Local Windows authentication is the only option, so
  the local administrator password must be provided at deployment time.
- **One concurrent session at a time.** The SKU is intended for interactive administration and demo work.
- **File copy and shareable-link features are not available.**

The local admin password is stored only in ignored local azd environment state and must never be written
to scenario documentation, scripts, or logs.

Because Entra sign-in is unavailable, the `MANAGEMENT_VM_ADMIN_PASSWORD` environment variable is a
required secure Bicep parameter with no default. Missing it causes the parameter build to fail with a
clear message; nothing is committed to source control.

## VM size, image, and disk

- **Size:** `Standard_B2ats_v2` (2 vCPU, 1 GiB, Gen2, Trusted Launch supported) is the smallest
  unrestricted burstable candidate available in Sweden Central at deployment time. A live SKU check
  returned `NotAvailableForSubscription` for `Standard_B1s`, so the default was raised to the smallest
  offer that both passes availability and supports Trusted Launch. Windows consumption compute lists at
  roughly USD 0.0189/hour (before disk and network); daily auto-shutdown keeps demo cost bounded.
  `B2ats_v2` does not support Accelerated Networking, so the NIC keeps it disabled.
- **Image:** `MicrosoftWindowsServer:WindowsServer:2025-datacenter-azure-edition:latest`. Sweden Central
  publishes this Gen2 SKU.
- **OS disk:** 128 GiB `StandardSSD_LRS` with `Delete` delete-option and `ReadWrite` caching.
- **Security:** `TrustedLaunch` security type with Secure Boot and vTPM enabled. `encryptionAtHost` is
  left disabled to avoid requiring the subscription-level feature flag.
- **Patching:** `patchMode = AutomaticByPlatform` with automatic updates enabled. Hotpatch is not turned
  on to keep the deployment robust when the subscription has not opted into that program.
- **Boot diagnostics:** enabled using platform-managed storage (no separate storage account).

## Network security

- The VM has **no public IP address**; the NIC is bound to the management subnet only.
- The management subnet is bound to a dedicated NSG that **relies exclusively on Azure's built-in
  default rules**. No custom `securityRules` are declared. Effective posture:
  - Inbound `AllowVNetInBound` (priority 65000) permits the Bastion Developer VNet-tunneled RDP session
    to reach the VM from the shared Bastion service.
  - Inbound `AllowAzureLoadBalancerInBound` (priority 65001) is reserved for platform probes.
  - Inbound `DenyAllInBound` (priority 65500) blocks every other source, including the public
    internet, so Internet-sourced RDP (`Tcp/3389`) is denied by default.
  - Outbound `AllowVnetOutBound` and `AllowInternetOutBound` permit management traffic (Azure CLI,
    Windows Update, CRL/OCSP, DNS to `168.63.129.16`) to flow out through the NAT Gateway.
  - Outbound `DenyAllOutBound` (priority 65500) catches everything not matched above.
- Custom Allow rules were **removed** after Azure rejected them with
  `SecurityRuleInvalidAccessType: Value provided: Allow Allowed values: Deny` on live deploys against
  both AVM `network-security-group` 0.5.3 (API `2025-05-01`) and 0.5.2 (API `2023-11-01`), with no
  Deny policy assignments in scope. The built-in defaults deliver the same intent for this workload
  (no public IP, Bastion Developer entry, NAT-only egress) without triggering the platform validation
  failure.
- The NAT Gateway attaches to the subnet at deployment time via the AVM virtual-network module and gives
  the VM a single Standard static outbound IP.

## Identity and role assignments

The management VM uses a system-assigned managed identity. Three role assignments are created after the
VM is provisioned:

| Scope | Role | Purpose |
| --- | --- | --- |
| Resource group | `Reader` | Enumerate resources for validation scripts. |
| Key Vault | `Key Vault Secrets User` | Read the demo banner secret over the private endpoint. |
| Azure Container Registry | `AcrPull` | Confirm the ACR image can be pulled from inside the VNet. |

The deploying user (`principalId`) already receives higher-privileged rights from the existing modules
(Key Vault Administrator and AcrPush). One additional narrow Reader assignment is created for the
deploying user when `principalId` is non-empty:

| Scope | Role | Purpose |
| --- | --- | --- |
| Management VM | `Reader` | Portal Bastion discovery of the VM. |

A NIC-scoped Reader assignment was intentionally **omitted**. Scoping a role assignment to a NIC
`existing` reference caused ARM to eagerly resolve the NIC before the VM module had created it,
producing `ResourceNotFound` during `azd up`. NIC visibility in the portal is provided by resource-group
`Reader` (when held by the caller) or by VM `Reader` combined with the caller's existing permissions,
which is sufficient for the Bastion Developer connect flow. Reliability outweighs the marginal benefit
of the narrower scope.

The assignment is guarded by `!empty(principalId)` so the deployment still succeeds when Azure Developer
CLI does not populate `AZURE_PRINCIPAL_ID` (for example in headless service-principal deployments where
the caller already has broader RBAC). Microsoft Entra RDP sign-in remains unavailable regardless of
role.

## Validated runtime state

The scenario has been end-to-end deployed and validated. Runtime evidence collected from a completed
deployment:

- VM `vm-mgmt-ogca-<env>` provisions as `Standard_B2ats_v2`, powers on with provisioning state
  `Succeeded`, and receives a private IP from the management subnet with no public IP attached.
- Bastion Developer host `bas-ogca-<env>` reaches provisioning state `Succeeded` and has no dedicated
  public IP.
- Management subnet is attached to the management NSG and NAT Gateway.
- VM identity roles are validated: `Reader` on the resource group, `AcrPull` on ACR, and
  `Key Vault Secrets User` on Key Vault.
- Deployer access is validated: `Reader` role assignment on the VM scope for Bastion discovery.

Guest validation from inside the VM (through Bastion Developer):

- ACR FQDN resolves to the private endpoint address in the private-endpoints subnet.
- Key Vault FQDN resolves to the private endpoint address in the private-endpoints subnet.
- TCP `443` connectivity succeeds to both private endpoints.
- Container App `/health/ready` returns HTTP 200.
- IMDS managed identity token request returns token type `Bearer`.

## Outputs

The template exposes the following management outputs:

- `managementVmName` — VM resource name.
- `managementVmPrivateIp` — Private IP allocated to the primary NIC. Sourced from the AVM VM module's
  typed output (`managementVm.outputs.nicConfigurations[0].ipConfigurations[0].privateIP`) rather than
  an `existing` NIC reference. Using a top-level `existing` NIC caused ARM to evaluate it before the VM
  module had created the NIC, producing `ResourceNotFound` on `azd up`. The typed module output is
  dependency-aware and resolves only after the VM module completes.
- `bastionHostName` — Name of the Bastion Developer resource.
- `bastionHostResourceId` — Full ARM resource ID of the Bastion resource.
- `managementVmPortalUrl` — Deep link to the Azure portal `Connect` blade for the VM. The password is
  never emitted as an output.

## Deployment order and dependencies

1. NSG, NAT Public IP, NAT Gateway (phase `all` only).
2. Virtual network — the management subnet inline associates the NSG and NAT Gateway when phase is `all`.
3. Existing security and compute modules (Key Vault, ACR, Log Analytics, Container Apps, etc.).
4. Bastion Developer (depends on the virtual network).
5. Management VM (depends on Bastion and the VNet).
6. Role assignments for the VM identity (Reader on RG, KV Secrets User, AcrPull) and, when
   `principalId` is provided, a narrow Reader assignment on the VM for the deploying user.

Phase behavior is preserved: partial phases (`foundation`, `security`, `compute`) continue to work as
before and simply skip the management plane. Only `phase = 'all'` provisions the VM, Bastion, NSG, and
NAT Gateway.

## AVM modules and rationale

| Purpose | Module | Version |
| --- | --- | --- |
| NSG | `br/public:avm/res/network/network-security-group` | 0.5.2 |
| Public IP (NAT) | `br/public:avm/res/network/public-ip-address` | 0.13.0 |
| NAT Gateway | `br/public:avm/res/network/nat-gateway` | 2.1.1 |
| Virtual network | `br/public:avm/res/network/virtual-network` | 0.10.2 |
| Bastion (Developer SKU) | `br/public:avm/res/network/bastion-host` | 0.8.2 |
| Windows VM | `br/public:avm/res/compute/virtual-machine` | 0.22.3 |

The NSG module is pinned to **0.5.2** (not the newer 0.5.3) and is deployed **without any custom
`securityRules`**. Both AVM 0.5.3 (`Microsoft.Network/networkSecurityGroups@2025-05-01`) and 0.5.2
(`2023-11-01`) rejected our custom Allow rules on live Sweden Central deployments with
`SecurityRuleInvalidAccessType: Value provided: Allow Allowed values: Deny`, even with no inherited
Deny policy assignments at RG scope. Because the workload has no public IP, uses Bastion Developer
(VNet tunnel) for RDP, and egresses through NAT, the platform default rules provide the required
posture on their own; the custom rules were removed. 0.5.2 remains the conservative pin — it is the
last version we have observed accepting rule-object mappings across both API versions we tested, so
it is retained until a future AVM release clarifies the 2025-05-01 rejection.

The Bastion module version 0.8.2 supports Developer SKU with `skuName = 'Developer'` and requires only
the target `virtualNetworkResourceId`. No `AzureBastionSubnet` or Bastion public IP is created. The
management NIC is created by the VM module itself, so no standalone network-interface module is used.

## Guest-side validation

No Custom Script Extension is attached to the VM. Bootstrap tooling installation is deferred to the
interactive session so the deployment stays robust. The following commands can be used during
validation after signing in through Bastion:

```powershell
# Install a lightweight tooling set (interactive session).
winget install --id Microsoft.AzureCLI -e --accept-package-agreements --accept-source-agreements
winget install --id Microsoft.PowerShell -e --accept-package-agreements --accept-source-agreements

# Validate managed identity and private endpoints from inside the VNet.
az login --identity
$acr = az acr show --name (azd env get-value AZURE_CONTAINER_REGISTRY_NAME) --query name -o tsv
az acr login --name $acr
$kv = azd env get-value AZURE_KEY_VAULT_NAME
az keyvault secret list --vault-name $kv --query "[].name" -o tsv
```

Expected validation outcomes:

- DNS resolution returns private endpoint addresses for ACR and Key Vault.
- TLS connectivity on TCP `443` succeeds to both services.
- Managed identity token retrieval through IMDS returns a `Bearer` token type.
- Application readiness endpoint returns HTTP 200 from the management VM.

Never echo the local administrator password in scripts or terminal history.
