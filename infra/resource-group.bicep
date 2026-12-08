targetScope = 'resourceGroup'

param location string
param sqlLocation string
param useFreeSqlDatabase bool = false
param sqlServerName string
param insightsName string
param environmentName string
param sessionId string
param createdAt string
param deployedBy string
param deployerObjectId string
param operatorName string
param cmsRepository string
param webRepository string
param cmsOidcSubjectPrefix string
param webOidcSubjectPrefix string

var tags = {
  'app-onboard-skill': 'true'
  'app-onboard-session-id': sessionId
  'created-at': createdAt
  environment: environmentName
  'deployed-by': deployedBy
}

module hosting 'modules/hosting.bicep' = {
  name: 'hosting-ci'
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
    cmsRepository: cmsRepository
    webRepository: webRepository
    cmsOidcSubjectPrefix: cmsOidcSubjectPrefix
    webOidcSubjectPrefix: webOidcSubjectPrefix
    initializeCms: false
    operatorIpAddress: ''
    // IAM is bootstrapped by the operator; CI cannot write role assignments.
    manageRoleAssignments: false
  }
}

output hosting object = hosting.outputs.configuration
