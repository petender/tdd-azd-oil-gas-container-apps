targetScope = 'resourceGroup'

@description('Azure region for all regional resources.')
@allowed([
  'swedencentral'
  'eastus2'
  'westus3'
])
param location string = 'swedencentral'

@description('Azure Developer CLI environment name.')
@minLength(1)
param environment string

@description('Project identifier used for naming and tags.')
param projectName string = 'oil-gas-container-apps'

@description('Owner value applied to all resource tags.')
param owner string = 'platform-team'

@description('Principal ID of the deploying user. Azure Developer CLI supplies this value when available.')
param principalId string = ''

@secure()
@description('Optional demo banner value to seed in Key Vault. Leave empty to use the application fallback.')
param demoSecretValue string = ''

@description('Optional operations email address for Azure Monitor alerts.')
param alertEmailAddress string = ''

@description('Deployment phase. Use all for a complete environment.')
@allowed([
  'all'
  'foundation'
  'security'
  'compute'
])
param phase string = 'all'

@description('Virtual network address space.')
param virtualNetworkAddressPrefix string = '10.20.0.0/20'

@description('Dedicated subnet delegated to the Container Apps managed environment.')
param containerAppsSubnetAddressPrefix string = '10.20.0.0/23'

@description('Subnet used only for private endpoints.')
param privateEndpointSubnetAddressPrefix string = '10.20.2.0/24'

@description('Dedicated management subnet for the Windows operations VM and Bastion Developer access path.')
param managementSubnetAddressPrefix string = '10.20.3.0/27'

@description('Maximum daily Log Analytics ingestion in GB.')
param logAnalyticsDailyQuotaGb string = '1'

@description('Minimum number of application replicas.')
@minValue(0)
param minReplicas int = 1

@description('Maximum number of application replicas.')
@minValue(1)
param maxReplicas int = 3

@description('Enable zone redundancy for the Container Apps environment and registry.')
param zoneRedundant bool = true

@description('Temporarily allow the Microsoft-hosted ACR quick build. Disable immediately after application deployment.')
param allowAcrRemoteBuildBootstrap bool = false

@description('Size of the Windows management VM. Standard_B2ats_v2 (2 vCPU / 1 GiB, Gen2, Trusted Launch) is the smallest unrestricted burstable candidate in Sweden Central; Standard_B1s returned NotAvailableForSubscription during a live SKU check.')
param managementVmSize string = 'Standard_B2ats_v2'

@description('Administrator username for the management VM. Avoid reserved Windows names such as admin or administrator.')
@minLength(1)
@maxLength(20)
param managementVmAdminUsername string = 'azureadmin'

@secure()
@minLength(12)
@description('Administrator password for the management VM. Populate via the MANAGEMENT_VM_ADMIN_PASSWORD environment variable; never commit a value.')
param managementVmAdminPassword string

var uniqueSuffix = uniqueString(resourceGroup().id)
var shortProjectName = 'ogca'
var tags = {
  Environment: environment
  ManagedBy: 'Bicep'
  Project: projectName
  SecurityControl: 'Ignore'
  Owner: owner
}
var virtualNetworkName = 'vnet-${shortProjectName}-${environment}'
var containerAppsSubnetName = 'snet-container-apps-${environment}'
var privateEndpointSubnetName = 'snet-private-endpoints-${environment}'
var managementSubnetName = 'snet-management-${environment}'
var logAnalyticsWorkspaceName = 'log-${shortProjectName}-${environment}'
var applicationInsightsName = 'appi-${shortProjectName}-${environment}'
var managedIdentityName = 'id-${shortProjectName}-${environment}'
var keyVaultName = take('kv-${shortProjectName}-${environment}-${uniqueSuffix}', 24)
var containerRegistryName = take('acr${shortProjectName}${replace(environment, '-', '')}${uniqueSuffix}', 50)
var managedEnvironmentName = 'cae-${shortProjectName}-${environment}'
var containerAppName = 'ca-${shortProjectName}-${environment}'
var actionGroupName = 'ag-${shortProjectName}-${environment}'
var actionGroupResourceId = resourceId('Microsoft.Insights/actionGroups', actionGroupName)
var keyVaultPrivateDnsZoneName = 'privatelink.vaultcore.azure.net'
var containerRegistryPrivateDnsZoneName = 'privatelink.azurecr.io'
var demoSecretName = 'demo-operations-banner'
var virtualNetworkResourceId = resourceId('Microsoft.Network/virtualNetworks', virtualNetworkName)
var containerAppsSubnetResourceId = resourceId(
  'Microsoft.Network/virtualNetworks/subnets',
  virtualNetworkName,
  containerAppsSubnetName
)
var privateEndpointSubnetResourceId = resourceId(
  'Microsoft.Network/virtualNetworks/subnets',
  virtualNetworkName,
  privateEndpointSubnetName
)
var managementSubnetResourceId = resourceId(
  'Microsoft.Network/virtualNetworks/subnets',
  virtualNetworkName,
  managementSubnetName
)
var logAnalyticsWorkspaceResourceId = resourceId(
  'Microsoft.OperationalInsights/workspaces',
  logAnalyticsWorkspaceName
)
var applicationInsightsResourceId = resourceId('Microsoft.Insights/components', applicationInsightsName)
var managedIdentityResourceId = resourceId('Microsoft.ManagedIdentity/userAssignedIdentities', managedIdentityName)
var keyVaultResourceId = resourceId('Microsoft.KeyVault/vaults', keyVaultName)
var containerRegistryResourceId = resourceId('Microsoft.ContainerRegistry/registries', containerRegistryName)
var managedEnvironmentResourceId = resourceId('Microsoft.App/managedEnvironments', managedEnvironmentName)
var containerAppResourceId = resourceId('Microsoft.App/containerApps', containerAppName)
var keyVaultSecretsUserRoleId = '4633458b-17de-408a-b874-0445c86b69e6'
var keyVaultAdministratorRoleId = '00482a5a-887f-4fb3-b363-3b7fe8e74483'
var acrPullRoleId = '7f951dda-4ed3-4680-a7ca-43fe172d538d'
var acrPushRoleId = '8311e382-0749-4cb8-b61a-304f252e45ec'
var monitoringMetricsPublisherRoleId = '3913510d-42f4-4e42-8a64-420c390055eb'
var readerRoleId = 'acdd72a7-3385-48ef-bd42-f606fba81ae7'

var managementVmName = take('vm-mgmt-${shortProjectName}-${environment}', 15)
var managementNicName = 'nic-mgmt-${shortProjectName}-${environment}'
var managementNsgName = 'nsg-mgmt-${shortProjectName}-${environment}'
var managementNatGatewayName = 'ng-mgmt-${shortProjectName}-${environment}'
var managementNatPublicIpName = 'pip-natmgmt-${shortProjectName}-${environment}'
var bastionHostName = 'bas-${shortProjectName}-${environment}'

resource resourceGroupTags 'Microsoft.Resources/tags@2024-03-01' = {
  name: 'default'
  properties: {
    tags: tags
  }
}

// Custom securityRules removed: both AVM 0.5.3 (API 2025-05-01) and 0.5.2 (API 2023-11-01)
// rejected our Allow rules with SecurityRuleInvalidAccessType. Rely on built-in default rules:
// inbound DenyAll blocks Internet/RDP, AllowVNetInBound supports Bastion Developer tunnel;
// outbound AllowVNetOutBound + AllowInternetOutBound reach Azure services through NAT Gateway.
module managementNsg 'br/public:avm/res/network/network-security-group:0.5.2' = if (phase == 'all') {
  params: {
    name: managementNsgName
    location: location
    tags: tags
  }
}

module managementNatPublicIp 'br/public:avm/res/network/public-ip-address:0.13.0' = if (phase == 'all') {
  params: {
    name: managementNatPublicIpName
    location: location
    skuName: 'Standard'
    skuTier: 'Regional'
    publicIPAllocationMethod: 'Static'
    availabilityZones: [1, 2, 3]
    tags: tags
  }
}

module managementNatGateway 'br/public:avm/res/network/nat-gateway:2.1.1' = if (phase == 'all') {
  params: {
    name: managementNatGatewayName
    location: location
    availabilityZone: -1
    idleTimeoutInMinutes: 10
    publicIpResourceIds: [
      managementNatPublicIp!.outputs.resourceId
    ]
    tags: tags
  }
}

module virtualNetwork 'br/public:avm/res/network/virtual-network:0.10.2' = if (phase == 'all' || phase == 'foundation') {
  params: {
    name: virtualNetworkName
    location: location
    addressPrefixes: [virtualNetworkAddressPrefix]
    subnets: [
      {
        name: containerAppsSubnetName
        addressPrefix: containerAppsSubnetAddressPrefix
        delegation: 'Microsoft.App/environments'
      }
      {
        name: privateEndpointSubnetName
        addressPrefix: privateEndpointSubnetAddressPrefix
        privateEndpointNetworkPolicies: 'Disabled'
      }
      union(
        {
          name: managementSubnetName
          addressPrefix: managementSubnetAddressPrefix
        },
        phase == 'all'
          ? {
              natGatewayResourceId: managementNatGateway!.outputs.resourceId
              networkSecurityGroupResourceId: managementNsg!.outputs.resourceId
            }
          : {}
      )
    ]
    tags: tags
  }
}

module logAnalyticsWorkspace 'br/public:avm/res/operational-insights/workspace:0.16.1' = if (phase == 'all' || phase == 'foundation') {
  params: {
    name: logAnalyticsWorkspaceName
    location: location
    dailyQuotaGb: logAnalyticsDailyQuotaGb
    dataRetention: 30
    features: {
      disableLocalAuth: true
      enableLogAccessUsingOnlyResourcePermissions: true
      immediatePurgeDataOn30Days: true
    }
    forceCmkForQuery: false
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
    skuName: 'PerGB2018'
    tags: tags
  }
}

module applicationInsights 'br/public:avm/res/insights/component:0.8.0' = if (phase == 'all' || phase == 'foundation') {
  params: {
    name: applicationInsightsName
    location: location
    workspaceResourceId: logAnalyticsWorkspace!.outputs.resourceId
    applicationType: 'web'
    disableLocalAuth: true
    publicNetworkAccessForIngestion: 'Enabled'
    publicNetworkAccessForQuery: 'Enabled'
    retentionInDays: 30
    samplingPercentage: 100
    tags: tags
  }
}

module actionGroup 'br/public:avm/res/insights/action-group:0.8.0' = if (phase == 'all' || phase == 'foundation') {
  params: {
    name: actionGroupName
    groupShortName: take('og-${environment}', 12)
    emailReceivers: empty(alertEmailAddress)
      ? []
      : [
          {
            name: 'operations'
            emailAddress: alertEmailAddress
            useCommonAlertSchema: true
          }
        ]
    tags: tags
  }
}

module appIdentity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = if (phase == 'all' || phase == 'security') {
  params: {
    name: managedIdentityName
    location: location
    tags: tags
  }
}

resource applicationInsightsResource 'Microsoft.Insights/components@2020-02-02' existing = {
  name: applicationInsightsName
}

resource applicationInsightsPublisherRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (phase == 'all' || phase == 'security') {
  name: guid(applicationInsightsResource.id, managedIdentityResourceId, monitoringMetricsPublisherRoleId)
  scope: applicationInsightsResource
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      monitoringMetricsPublisherRoleId
    )
    principalId: phase == 'all'
      ? appIdentity!.outputs.principalId
      : reference(managedIdentityResourceId, '2024-11-30').principalId
    principalType: 'ServicePrincipal'
  }
  dependsOn: [applicationInsights]
}

module keyVaultPrivateDnsZone 'br/public:avm/res/network/private-dns-zone:0.8.1' = if (phase == 'all' || phase == 'security') {
  params: {
    name: keyVaultPrivateDnsZoneName
    virtualNetworkLinks: [
      {
        name: 'link-${shortProjectName}-${environment}'
        virtualNetworkResourceId: virtualNetworkResourceId
        registrationEnabled: false
        tags: tags
      }
    ]
    tags: tags
  }
}

module containerRegistryPrivateDnsZone 'br/public:avm/res/network/private-dns-zone:0.8.1' = if (phase == 'all' || phase == 'security') {
  params: {
    name: containerRegistryPrivateDnsZoneName
    virtualNetworkLinks: [
      {
        name: 'link-${shortProjectName}-${environment}'
        virtualNetworkResourceId: virtualNetworkResourceId
        registrationEnabled: false
        tags: tags
      }
    ]
    tags: tags
  }
}

module keyVault 'br/public:avm/res/key-vault/vault:0.14.2' = if (phase == 'all' || phase == 'security') {
  params: {
    name: keyVaultName
    location: location
    enablePurgeProtection: true
    enableRbacAuthorization: true
    enableSoftDelete: true
    enableVaultForDeployment: false
    enableVaultForDiskEncryption: false
    enableVaultForTemplateDeployment: false
    networkAcls: {
      bypass: 'None'
      defaultAction: 'Deny'
    }
    privateEndpoints: [
      {
        name: 'pe-${keyVaultName}'
        service: 'vault'
        subnetResourceId: privateEndpointSubnetResourceId
        privateDnsZoneGroup: {
          name: 'default'
          privateDnsZoneGroupConfigs: [
            {
              name: 'vault'
              privateDnsZoneResourceId: keyVaultPrivateDnsZone!.outputs.resourceId
            }
          ]
        }
        tags: tags
      }
    ]
    publicNetworkAccess: 'Disabled'
    roleAssignments: concat(
      [
        {
          name: guid(keyVaultResourceId, appIdentity!.outputs.principalId, keyVaultSecretsUserRoleId)
          principalId: appIdentity!.outputs.principalId
          principalType: 'ServicePrincipal'
          roleDefinitionIdOrName: keyVaultSecretsUserRoleId
        }
      ],
      empty(principalId)
        ? []
        : [
            {
              name: guid(keyVaultResourceId, principalId, keyVaultAdministratorRoleId)
              principalId: principalId
              principalType: 'User'
              roleDefinitionIdOrName: keyVaultAdministratorRoleId
            }
          ]
    )
    sku: 'standard'
    softDeleteRetentionInDays: 90
    diagnosticSettings: [
      {
        name: 'diag-${keyVaultName}'
        workspaceResourceId: phase == 'all'
          ? logAnalyticsWorkspace!.outputs.resourceId
          : logAnalyticsWorkspaceResourceId
        logCategoriesAndGroups: [
          {
            categoryGroup: 'allLogs'
          }
        ]
        metricCategories: [
          {
            category: 'AllMetrics'
          }
        ]
      }
    ]
    tags: tags
  }
}

module demoSecret 'br/public:avm/res/key-vault/vault/secret:0.1.1' = if ((phase == 'all' || phase == 'security') && !empty(demoSecretValue)) {
  params: {
    keyVaultName: keyVault!.outputs.name
    name: demoSecretName
    value: demoSecretValue
    #disable-next-line use-secure-value-for-secure-inputs
    contentType: 'text/plain; purpose=demo-banner'
    tags: tags
  }
}

module containerRegistry 'br/public:avm/res/container-registry/registry:0.13.1' = if (phase == 'all' || phase == 'security') {
  params: {
    name: containerRegistryName
    location: location
    acrAdminUserEnabled: false
    acrSku: 'Premium'
    anonymousPullEnabled: false
    exportPolicyStatus: allowAcrRemoteBuildBootstrap ? 'enabled' : 'disabled'
    networkRuleBypassAllowedForTasks: true
    networkRuleBypassOptions: 'AzureServices'
    networkRuleSetDefaultAction: allowAcrRemoteBuildBootstrap ? 'Allow' : 'Deny'
    privateEndpoints: [
      {
        name: 'pe-${containerRegistryName}'
        service: 'registry'
        subnetResourceId: privateEndpointSubnetResourceId
        privateDnsZoneGroup: {
          name: 'default'
          privateDnsZoneGroupConfigs: [
            {
              name: 'registry'
              privateDnsZoneResourceId: containerRegistryPrivateDnsZone!.outputs.resourceId
            }
          ]
        }
        tags: tags
      }
    ]
    publicNetworkAccess: allowAcrRemoteBuildBootstrap ? 'Enabled' : 'Disabled'
    retentionPolicyDays: 15
    retentionPolicyStatus: 'enabled'
    roleAssignmentMode: 'LegacyRegistryPermissions'
    roleAssignments: concat(
      [
        {
          name: guid(containerRegistryResourceId, appIdentity!.outputs.principalId, acrPullRoleId)
          principalId: appIdentity!.outputs.principalId
          principalType: 'ServicePrincipal'
          roleDefinitionIdOrName: acrPullRoleId
        }
      ],
      empty(principalId)
        ? []
        : [
            {
              name: guid(containerRegistryResourceId, principalId, acrPushRoleId)
              principalId: principalId
              principalType: 'User'
              roleDefinitionIdOrName: acrPushRoleId
            }
          ]
    )
    softDeletePolicyStatus: 'disabled'
    zoneRedundancy: zoneRedundant ? 'Enabled' : 'Disabled'
    diagnosticSettings: [
      {
        name: 'diag-${containerRegistryName}'
        workspaceResourceId: phase == 'all'
          ? logAnalyticsWorkspace!.outputs.resourceId
          : logAnalyticsWorkspaceResourceId
        logCategoriesAndGroups: [
          {
            categoryGroup: 'allLogs'
          }
        ]
        metricCategories: [
          {
            category: 'AllMetrics'
          }
        ]
      }
    ]
    tags: tags
  }
}

module managedEnvironment 'br/public:avm/res/app/managed-environment:0.16.0' = if (phase == 'all' || phase == 'compute') {
  params: {
    name: managedEnvironmentName
    location: location
    infrastructureResourceGroupName: take('ME_${managedEnvironmentName}_${uniqueSuffix}', 63)
    infrastructureSubnetResourceId: containerAppsSubnetResourceId
    internal: false
    publicNetworkAccess: 'Enabled'
    peerTrafficEncryption: true
    workloadProfiles: [
      {
        name: 'Consumption'
        workloadProfileType: 'Consumption'
      }
    ]
    zoneRedundant: zoneRedundant
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsWorkspaceResourceId: phase == 'all'
        ? logAnalyticsWorkspace!.outputs.resourceId
        : logAnalyticsWorkspaceResourceId
    }
    diagnosticSettings: [
      {
        name: 'diag-${managedEnvironmentName}'
        workspaceResourceId: phase == 'all'
          ? logAnalyticsWorkspace!.outputs.resourceId
          : logAnalyticsWorkspaceResourceId
      }
    ]
    tags: tags
  }
}

module containerApp 'br/public:avm/res/app/container-app:0.23.0' = if (phase == 'all' || phase == 'compute') {
  params: {
    name: containerAppName
    location: location
    environmentResourceId: phase == 'all'
      ? managedEnvironment!.outputs.resourceId
      : managedEnvironmentResourceId
    activeRevisionsMode: 'Single'
    ingressAllowInsecure: false
    ingressExternal: true
    ingressTargetPort: 8080
    ingressTransport: 'http'
    managedIdentities: {
      userAssignedResourceIds: [managedIdentityResourceId]
    }
    registries: [
      {
        server: '${containerRegistryName}.azurecr.io'
        identity: managedIdentityResourceId
      }
    ]
    containers: [
      {
        name: 'web'
        image: 'mcr.microsoft.com/dotnet/samples:aspnetapp'
        env: [
          {
            name: 'AZURE_CLIENT_ID'
            value: phase == 'all'
              ? appIdentity!.outputs.clientId
              : reference(managedIdentityResourceId, '2024-11-30').clientId
          }
          {
            name: 'KEY_VAULT_URI'
            value: 'https://${keyVaultName}${az.environment().suffixes.keyvaultDns}/'
          }
          {
            name: 'APPLICATIONINSIGHTS_CONNECTION_STRING'
            value: phase == 'all'
              ? applicationInsights!.outputs.connectionString
              : reference(applicationInsightsResourceId, '2020-02-02').ConnectionString
          }
        ]
        probes: [
          {
            type: 'Liveness'
            tcpSocket: {
              port: 8080
            }
            initialDelaySeconds: 10
            periodSeconds: 30
            timeoutSeconds: 5
            failureThreshold: 3
          }
          {
            type: 'Readiness'
            tcpSocket: {
              port: 8080
            }
            initialDelaySeconds: 5
            periodSeconds: 10
            timeoutSeconds: 5
            failureThreshold: 3
          }
        ]
        resources: {
          cpu: json('0.5')
          memory: '1Gi'
        }
      }
    ]
    scaleSettings: {
      minReplicas: minReplicas
      maxReplicas: maxReplicas
      rules: [
        {
          name: 'http-concurrency'
          http: {
            metadata: {
              concurrentRequests: '50'
            }
          }
        }
      ]
    }
    diagnosticSettings: [
      {
        name: 'diag-${containerAppName}'
        workspaceResourceId: logAnalyticsWorkspaceResourceId
        metricCategories: [
          {
            category: 'AllMetrics'
          }
        ]
      }
    ]
    tags: union(tags, {
      'azd-service-name': 'web'
    })
  }
  dependsOn: [
    containerRegistry
  ]
}

module containerAppRestartAlert 'br/public:avm/res/insights/metric-alert:0.4.1' = if (phase == 'all' || phase == 'compute') {
  params: {
    name: 'alert-${containerAppName}-restarts'
    alertDescription: 'Container App restarted more than three times in a 15-minute window.'
    actions: [
      phase == 'all' ? actionGroup!.outputs.resourceId : actionGroupResourceId
    ]
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.SingleResourceMultipleMetricCriteria'
      allof: [
        {
          criterionType: 'StaticThresholdCriterion'
          dimensions: []
          metricName: 'RestartCount'
          metricNamespace: 'Microsoft.App/containerApps'
          name: 'ExcessiveRestarts'
          operator: 'GreaterThan'
          threshold: 3
          timeAggregation: 'Total'
        }
      ]
    }
    evaluationFrequency: 'PT5M'
    scopes: [containerAppResourceId]
    severity: 2
    tags: tags
    windowSize: 'PT15M'
  }
  dependsOn: [containerApp]
}

module bastionHost 'br/public:avm/res/network/bastion-host:0.8.2' = if (phase == 'all') {
  params: {
    name: bastionHostName
    location: location
    virtualNetworkResourceId: virtualNetwork!.outputs.resourceId
    skuName: 'Developer'
    tags: tags
  }
}

module managementVm 'br/public:avm/res/compute/virtual-machine:0.22.3' = if (phase == 'all') {
  params: {
    name: managementVmName
    location: location
    availabilityZone: -1
    vmSize: managementVmSize
    osType: 'Windows'
    #disable-next-line use-secure-value-for-secure-inputs
    adminUsername: managementVmAdminUsername
    adminPassword: managementVmAdminPassword
    computerName: managementVmName
    imageReference: {
      publisher: 'MicrosoftWindowsServer'
      offer: 'WindowsServer'
      sku: '2025-datacenter-azure-edition'
      version: 'latest'
    }
    osDisk: {
      caching: 'ReadWrite'
      createOption: 'FromImage'
      deleteOption: 'Delete'
      diskSizeGB: 128
      managedDisk: {
        storageAccountType: 'StandardSSD_LRS'
      }
    }
    nicConfigurations: [
      {
        name: managementNicName
        deleteOption: 'Delete'
        enableAcceleratedNetworking: false
        ipConfigurations: [
          {
            name: 'ipconfig1'
            subnetResourceId: managementSubnetResourceId
          }
        ]
      }
    ]
    securityType: 'TrustedLaunch'
    secureBootEnabled: true
    vTpmEnabled: true
    encryptionAtHost: false
    bootDiagnostics: true
    managedIdentities: {
      systemAssigned: true
    }
    enableAutomaticUpdates: true
    patchMode: 'AutomaticByPlatform'
    extensionAntiMalwareConfig: {
      enabled: false
    }
    tags: tags
  }
  dependsOn: [
    bastionHost
  ]
}

resource managementVmReaderRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (phase == 'all') {
  name: guid(resourceGroup().id, 'management-vm-reader', managementVmName)
  scope: resourceGroup()
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', readerRoleId)
    principalId: managementVm!.outputs.systemAssignedMIPrincipalId!
    principalType: 'ServicePrincipal'
    description: 'Allow the management VM identity to enumerate resource-group scoped resources for validation scripts.'
  }
}

resource managementKeyVaultResource 'Microsoft.KeyVault/vaults@2024-11-01' existing = if (phase == 'all') {
  name: keyVaultName
}

resource managementVmKeyVaultRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (phase == 'all') {
  name: guid(keyVaultResourceId, 'management-vm-kv-secrets-user', managementVmName)
  scope: managementKeyVaultResource
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultSecretsUserRoleId)
    principalId: managementVm!.outputs.systemAssignedMIPrincipalId!
    principalType: 'ServicePrincipal'
    description: 'Allow the management VM identity to read Key Vault secrets for validation.'
  }
  dependsOn: [
    keyVault
  ]
}

resource managementContainerRegistryResource 'Microsoft.ContainerRegistry/registries@2023-11-01-preview' existing = if (phase == 'all') {
  name: containerRegistryName
}

resource managementVmAcrPullRoleAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (phase == 'all') {
  name: guid(containerRegistryResourceId, 'management-vm-acrpull', managementVmName)
  scope: managementContainerRegistryResource
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRoleId)
    principalId: managementVm!.outputs.systemAssignedMIPrincipalId!
    principalType: 'ServicePrincipal'
    description: 'Allow the management VM identity to pull container images for validation.'
  }
  dependsOn: [
    containerRegistry
  ]
}

resource managementVmResource 'Microsoft.Compute/virtualMachines@2024-07-01' existing = {
  name: managementVmName
}

resource managementVmDeployerReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (phase == 'all' && !empty(principalId)) {
  name: guid(resourceGroup().id, managementVmName, principalId, 'deployer-vm-reader')
  scope: managementVmResource
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', readerRoleId)
    principalId: principalId
    principalType: 'User'
    description: 'Reader on management VM so the deploying user can enumerate it for portal Bastion discovery. NIC visibility comes from resource-group Reader (if held) or VM Reader plus caller permissions; a NIC-scoped Reader assignment was intentionally omitted to avoid ARM eager-lookup ordering issues.'
  }
  dependsOn: [managementVm]
}

@description('Stable suffix used by every globally unique resource name.')
output uniqueSuffix string = uniqueSuffix

@description('Resource ID of the virtual network when the foundation phase is deployed.')
output virtualNetworkResourceId string = phase == 'all' || phase == 'foundation'
  ? virtualNetwork!.outputs.resourceId
  : ''

@description('Public HTTPS endpoint of the Container App when the compute phase is deployed.')
output webEndpoint string = phase == 'all' || phase == 'compute'
  ? 'https://${containerApp!.outputs.fqdn}'
  : ''

@description('Name of the Azure Container Registry used by Azure Developer CLI.')
output AZURE_CONTAINER_REGISTRY_NAME string = containerRegistryName

@description('Login endpoint of the Azure Container Registry used by Azure Developer CLI.')
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = '${containerRegistryName}.azurecr.io'

@description('Resource group containing the Azure Container Registry.')
output AZURE_CONTAINER_REGISTRY_RESOURCE_GROUP string = resourceGroup().name

@description('Name of the deployed Container App used by Azure Developer CLI.')
output AZURE_CONTAINER_APP_NAME string = containerAppName

@description('Resource group containing the deployed Container App.')
output AZURE_CONTAINER_APP_RESOURCE_GROUP string = resourceGroup().name

@description('Name of the Windows management VM when the management plane is deployed.')
output managementVmName string = phase == 'all' ? managementVm!.outputs.name : ''

@description('Private IP address of the management VM primary NIC.')
output managementVmPrivateIp string = phase == 'all'
  ? managementVm!.outputs.nicConfigurations[0].ipConfigurations[0].privateIP!
  : ''

@description('Name of the Azure Bastion Developer resource used to connect to the management VM.')
output bastionHostName string = phase == 'all' ? bastionHost!.outputs.name : ''

@description('Resource ID of the Azure Bastion Developer resource.')
output bastionHostResourceId string = phase == 'all' ? bastionHost!.outputs.resourceId : ''

@description('Azure portal deep link to open a Bastion session for the management VM.')
output managementVmPortalUrl string = phase == 'all'
  ? 'https://portal.azure.com/#@/resource${managementVm!.outputs.resourceId}/connect'
  : ''