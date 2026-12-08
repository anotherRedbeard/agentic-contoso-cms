param location string
param sqlLocation string = location
param useFreeSqlDatabase bool = false
param tags object
param deployerObjectId string
param operatorName string
param operatorIpAddress string
param cmsRepository string
param webRepository string
param cmsOidcSubjectPrefix string
param webOidcSubjectPrefix string
param initializeCms bool
param environmentName string = 'contoso-dev-afee'
param planName string = 'asp-${environmentName}'
param cmsAppName string = 'app-${environmentName}-cms'
param webAppName string = 'app-${environmentName}-web'
param cmsDeployIdentityName string = 'id-${environmentName}-cms-deploy'
param webDeployIdentityName string = 'id-${environmentName}-web-deploy'
param sqlServerName string = 'sql-contoso-dev-afee-2'
param sqlDatabaseName string = 'contoso'
param keyVaultName string = 'kv-${environmentName}'
param workspaceName string = 'log-${environmentName}'
param insightsName string = 'appi-contoso-dev-afee-cms'
param infraDeployIdentityName string = 'id-${environmentName}-infra-deploy'
param manageRoleAssignments bool = true

resource plan 'Microsoft.Web/serverfarms@2025-03-01' = {
  name: planName
  location: location
  tags: tags
  kind: 'linux'
  sku: {
    name: 'B2'
    capacity: 1
  }
  properties: {
    reserved: true
  }
}

resource workspace 'Microsoft.OperationalInsights/workspaces@2026-03-01' = {
  name: workspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
    workspaceCapping: {
      dailyQuotaGb: 1
    }
  }
}

resource insights 'Microsoft.Insights/components@2020-02-02' = {
  name: insightsName
  location: location
  tags: tags
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: workspace.id
    IngestionMode: 'LogAnalytics'
  }
}

resource infraDeployIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' = {
  name: infraDeployIdentityName
  location: location
  tags: tags
}

resource infraFederation 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2024-11-30' = {
  parent: infraDeployIdentity
  name: 'github-dev-infra'
  properties: {
    issuer: 'https://token.actions.githubusercontent.com'
    subject: '${cmsOidcSubjectPrefix}:environment:dev-infra'
    audiences: ['api://AzureADTokenExchange']
  }
}

resource infraDeployRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (manageRoleAssignments) {
  name: guid(resourceGroup().id, infraDeployIdentity.id, 'contributor')
  properties: {
    principalId: infraDeployIdentity.properties.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b24988ac-6180-42a0-ab88-20f7382dd24c'
    )
  }
}

resource vault 'Microsoft.KeyVault/vaults@2025-05-01' = {
  name: keyVaultName
  location: location
  tags: tags
  properties: {
    tenantId: tenant().tenantId
    sku: {
      family: 'A'
      name: 'standard'
    }
    enableRbacAuthorization: true
    enableSoftDelete: true
    enablePurgeProtection: true
    softDeleteRetentionInDays: 7
    publicNetworkAccess: 'Enabled'
  }
}

resource operatorVaultRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (manageRoleAssignments) {
  name: guid(vault.id, deployerObjectId, 'secrets-officer')
  scope: vault
  properties: {
    principalId: deployerObjectId
    principalType: 'User'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'
    )
  }
}

resource sql 'Microsoft.Sql/servers@2025-01-01' = {
  name: sqlServerName
  location: sqlLocation
  tags: tags
  properties: {
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'
    administrators: {
      administratorType: 'ActiveDirectory'
      azureADOnlyAuthentication: true
      login: operatorName
      sid: deployerObjectId
      tenantId: tenant().tenantId
      principalType: 'User'
    }
  }
}

resource database 'Microsoft.Sql/servers/databases@2025-01-01' = {
  parent: sql
  name: sqlDatabaseName
  location: sqlLocation
  tags: tags
  sku: useFreeSqlDatabase ? {
    name: 'GP_S_Gen5'
    tier: 'GeneralPurpose'
    family: 'Gen5'
    capacity: 2
  } : {
    name: 'S0'
    tier: 'Standard'
    capacity: 10
  }
  properties: union({
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    requestedBackupStorageRedundancy: 'Local'
  }, useFreeSqlDatabase ? {
    maxSizeBytes: 34359738368
    useFreeLimit: true
    freeLimitExhaustionBehavior: 'AutoPause'
  } : {})
}

resource operatorFirewall 'Microsoft.Sql/servers/firewallRules@2025-01-01' = if (!empty(operatorIpAddress)) {
  parent: sql
  name: 'setup-operator'
  properties: {
    startIpAddress: operatorIpAddress
    endIpAddress: operatorIpAddress
  }
}

var commonSettings = {
  ASPNETCORE_ENVIRONMENT: 'Production'
  ASPNETCORE_FORWARDEDHEADERS_ENABLED: 'true'
  SCM_DO_BUILD_DURING_DEPLOYMENT: 'false'
  ENABLE_ORYX_BUILD: 'false'
  WEBSITES_ENABLE_APP_SERVICE_STORAGE: 'true'
  ApplicationInsightsAgent_EXTENSION_VERSION: '~3'
  XDT_MicrosoftApplicationInsights_Mode: 'recommended'
  XDT_MicrosoftApplicationInsights_PreemptSdk: '1'
  APPINSIGHTS_JAVASCRIPT_ENABLED: 'false'
}

module cms 'app.bicep' = {
  name: 'cms'
  params: {
    location: location
    tags: tags
    appName: cmsAppName
    deployIdentityName: cmsDeployIdentityName
    planId: plan.id
    oidcSubjectPrefix: cmsOidcSubjectPrefix
    isCms: true
    appSettings: union(
      commonSettings,
      {
        APPLICATIONINSIGHTS_CONNECTION_STRING: insights.properties.ConnectionString
        Catalog__UseSharedSnapshot: 'false'
        ConnectionStrings__umbracoDbDSN: 'Server=tcp:${sql.properties.fullyQualifiedDomainName},1433;Database=${database.name};Authentication=Active Directory Managed Identity;Encrypt=True;TrustServerCertificate=False;'
        ConnectionStrings__umbracoDbDSN_ProviderName: 'Microsoft.Data.SqlClient'
        Umbraco__CMS__Global__UseHttps: 'true'
        Umbraco__CMS__Global__UmbracoMediaPhysicalRootPath: '/home/contoso/media'
        Umbraco__CMS__Hosting__LocalTempStorageLocation: 'EnvironmentTemp'
        Umbraco__CMS__Examine__LuceneDirectoryFactory: 'SyncedTempFileSystemDirectoryFactory'
        Umbraco__CMS__Imaging__HMACSecretKey: '@Microsoft.KeyVault(SecretUri=${vault.properties.vaultUri}secrets/cms-imaging-key/)'
        Umbraco__CMS__Unattended__InstallUnattended: string(initializeCms)
      },
      initializeCms
        ? {
            Umbraco__CMS__Unattended__UnattendedUserName: 'Contoso Administrator'
            Umbraco__CMS__Unattended__UnattendedUserEmail: 'admin@contoso.example'
            Umbraco__CMS__Unattended__UnattendedUserPassword: '@Microsoft.KeyVault(SecretUri=${vault.properties.vaultUri}secrets/cms-admin-password/)'
          }
        : {}
    )
    manageRoleAssignments: manageRoleAssignments
  }
}

resource cmsVaultRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (manageRoleAssignments) {
  name: guid(vault.id, resourceId('Microsoft.Web/sites', cmsAppName), 'secrets-user')
  scope: vault
  properties: {
    principalId: cms.outputs.configuration.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '4633458b-17de-408a-b874-0445c86b69e6'
    )
  }
}

module cmsFirewall 'firewall.bicep' = {
  name: 'cms-firewall'
  params: {
    sqlServerName: sql.name
    outboundAddresses: split(cms.outputs.configuration.possibleOutboundIpAddresses, ',')
  }
}

module web 'app.bicep' = {
  name: 'web'
  params: {
    location: location
    tags: tags
    appName: webAppName
    deployIdentityName: webDeployIdentityName
    planId: plan.id
    oidcSubjectPrefix: webOidcSubjectPrefix
    appSettings: union(commonSettings, {
      APPLICATIONINSIGHTS_CONNECTION_STRING: insights.properties.ConnectionString
      Cms__BaseUrl: 'https://${cms.outputs.configuration.hostName}'
    })
    manageRoleAssignments: manageRoleAssignments
  }
}

output configuration object = {
  cms: cms.outputs.configuration
  web: web.outputs.configuration
  sqlServerName: sql.name
  sqlHostName: sql.properties.fullyQualifiedDomainName
  sqlDatabaseName: database.name
  keyVaultName: vault.name
  insightsName: insights.name
  infraDeployClientId: infraDeployIdentity.properties.clientId
  workspaceName: workspace.name
  tenantId: tenant().tenantId
  subscriptionId: subscription().subscriptionId
  cmsRepository: cmsRepository
  webRepository: webRepository
}
