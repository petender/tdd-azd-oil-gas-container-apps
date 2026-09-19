using './main.bicep'

param location = readEnvironmentVariable('AZURE_LOCATION', 'swedencentral')
param environment = readEnvironmentVariable('AZURE_ENV_NAME', 'dev')
param projectName = 'oil-gas-container-apps'
param owner = readEnvironmentVariable('AZURE_PRINCIPAL_NAME', 'azd-user')
param principalId = readEnvironmentVariable('AZURE_PRINCIPAL_ID', '')
param demoSecretValue = readEnvironmentVariable('DEMO_SECRET_VALUE', '')
param alertEmailAddress = readEnvironmentVariable('AZURE_ALERT_EMAIL', '')
param phase = 'all'
param logAnalyticsDailyQuotaGb = '1'
param minReplicas = 1
param maxReplicas = 3
param zoneRedundant = true
param allowAcrRemoteBuildBootstrap = bool(readEnvironmentVariable('ACR_REMOTE_BUILD_BOOTSTRAP', 'false'))
param managementVmAdminUsername = readEnvironmentVariable('MANAGEMENT_VM_ADMIN_USERNAME', 'azureadmin')
param managementVmAdminPassword = readEnvironmentVariable('MANAGEMENT_VM_ADMIN_PASSWORD')