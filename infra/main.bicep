targetScope = 'subscription'

param location string = 'eastus2'
param sqlLocation string = location
param useFreeSqlDatabase bool = false
param sqlServerName string = 'sql-contoso-dev-afee-2'
param insightsName string = 'appi-contoso-dev-afee-cms'
param resourceGroupName string = 'rg-contoso-dev-afee'
@description('Existing operator-managed resource-group tags to preserve on redeployment.')
param resourceGroupTags object = {}
param environmentName string = 'contoso-dev-afee'
param sessionId string = 'afeec1d1-9786-44b3-a1a2-fd850a4e24ef'
param deployedBy string
param deployerObjectId string
param operatorName string
@description('Public IPv4 address permitted to initialize SQL. Remove it after setup.')
param operatorIpAddress string = ''
param cmsRepository string = 'anotherRedbeard/agentic-contoso-cms'
param webRepository string = 'anotherRedbeard/agentic-contoso-web'
param cmsOidcSubjectPrefix string
param webOidcSubjectPrefix string
@description('Enable only for the first hosted installation; use false afterwards.')
param initializeCms bool = false
param createdAt string = utcNow()

var tags = {
  'app-onboard-skill': 'true'
  'app-onboard-session-id': sessionId
  'created-at': createdAt
  environment: environmentName
  'deployed-by': deployedBy
}

resource resourceGroup 'Microsoft.Resources/resourceGroups@2025-04-01' = {
  name: resourceGroupName
  location: location
  tags: union(resourceGroupTags, tags)
}

module hosting 'modules/hosting.bicep' = {
  name: 'hosting'
  scope: resourceGroup
  params: {
    location: location
    sqlLocation: sqlLocation
    useFreeSqlDatabase: useFreeSqlDatabase
    sqlServerName: sqlServerName
    insightsName: insightsName
    tags: tags
    environmentName: environmentName
    deployerObjectId: deployerObjectId
    operatorName: operatorName
    operatorIpAddress: operatorIpAddress
    cmsRepository: cmsRepository
    webRepository: webRepository
    cmsOidcSubjectPrefix: cmsOidcSubjectPrefix
    webOidcSubjectPrefix: webOidcSubjectPrefix
    initializeCms: initializeCms
  }
}

output resourceGroup string = resourceGroup.name
output hosting object = hosting.outputs.configuration
output ciParameters object = {
  location: location
  sqlLocation: sqlLocation
  useFreeSqlDatabase: useFreeSqlDatabase
  sqlServerName: sqlServerName
  insightsName: insightsName
  environmentName: environmentName
  sessionId: sessionId
  createdAt: createdAt
  deployedBy: deployedBy
  deployerObjectId: deployerObjectId
  operatorName: operatorName
  cmsRepository: cmsRepository
  webRepository: webRepository
  cmsOidcSubjectPrefix: cmsOidcSubjectPrefix
  webOidcSubjectPrefix: webOidcSubjectPrefix
}
