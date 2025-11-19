// Main Bicep template for Voice Agent Avatar Retail Solution
targetScope = 'resourceGroup'

// ============================================================================
// PARAMETERS
// ============================================================================

@description('Name of the application (used as prefix for resources)')
@minLength(3)
@maxLength(20)
param appName string = 'voiceagent'

@description('Location for all resources')
param location string = resourceGroup().location

@description('Environment name (dev, staging, prod)')
@allowed([
  'dev'
  'staging'
  'prod'
])
param environment string = 'dev'

@description('Container Registry name')
param containerRegistryName string = '${appName}acr${uniqueString(resourceGroup().id)}'

@description('Container App Environment name')
param containerAppEnvName string = '${appName}-env-${environment}'

@description('Container App name')
param containerAppName string = '${appName}-app-${environment}'

@description('Azure OpenAI endpoint URL')
param azureOpenAIEndpoint string

@description('Azure OpenAI deployment name for GPT-4 Realtime')
param azureOpenAIDeploymentName string = 'gpt-4o-realtime-preview'

@description('Azure OpenAI API Key')
@secure()
param azureOpenAIApiKey string

@description('Azure AI Search service name')
param searchServiceName string = '${appName}-search-${uniqueString(resourceGroup().id)}'

@description('Azure AI Search SKU')
@allowed([
  'free'
  'basic'
  'standard'
  'standard2'
  'standard3'
])
param searchServiceSku string = 'basic'

@description('Avatar character name (lisa, james, michelle)')
param avatarCharacter string = 'lisa'

@description('Avatar style (optional)')
param avatarStyle string = 'casual-sitting'

@description('Container image tag')
param containerImageTag string = 'latest'

@description('E-commerce API URL')
param ecomApiUrl string = ''

@description('Logic App URL for shipment')
param logicAppUrlShipment string = ''

@description('Logic App URL for call log')
param logicAppUrlCallLog string = ''

@description('Minimum replicas for Container App')
@minValue(0)
@maxValue(30)
param minReplicas int = 1

@description('Maximum replicas for Container App')
@minValue(1)
@maxValue(30)
param maxReplicas int = 10

@description('Storage account name for conversation logs')
param storageAccountName string = '${appName}st${uniqueString(resourceGroup().id)}'

@description('Cosmos DB account name for call analytics')
param cosmosDbAccountName string = '${appName}-cosmos-${uniqueString(resourceGroup().id)}'

@description('SQL Server name for order tracking')
param sqlServerName string = '${appName}-sql-${uniqueString(resourceGroup().id)}'

@description('SQL Database name')
param sqlDatabaseName string = 'ContosoRetail'

@description('SQL Administrator username')
param sqlAdminUsername string = 'sqladmin'

@description('SQL Administrator password')
@secure()
param sqlAdminPassword string

// ============================================================================
// VARIABLES
// ============================================================================

var tags = {
  environment: environment
  application: 'VoiceAgent-Avatar-Retail'
  managedBy: 'Bicep'
}

var logAnalyticsWorkspaceName = '${appName}-logs-${environment}'

// ============================================================================
// RESOURCES
// ============================================================================

// Log Analytics Workspace
resource logAnalyticsWorkspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' = {
  name: logAnalyticsWorkspaceName
  location: location
  tags: tags
  properties: {
    sku: {
      name: 'PerGB2018'
    }
    retentionInDays: 30
  }
}

// Container Registry
resource containerRegistry 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: containerRegistryName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
  }
  properties: {
    adminUserEnabled: true
  }
}

// Azure AI Search
resource searchService 'Microsoft.Search/searchServices@2023-11-01' = {
  name: searchServiceName
  location: location
  tags: tags
  sku: {
    name: searchServiceSku
  }
  properties: {
    replicaCount: 1
    partitionCount: 1
    hostingMode: 'default'
  }
}

// Storage Account for conversation logs
resource storageAccount 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  tags: tags
  sku: {
    name: 'Standard_LRS'
  }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    supportsHttpsTrafficOnly: true
    minimumTlsVersion: 'TLS1_2'
  }
}

// Cosmos DB Account for call analytics
resource cosmosDbAccount 'Microsoft.DocumentDB/databaseAccounts@2023-11-15' = {
  name: cosmosDbAccountName
  location: location
  tags: tags
  kind: 'GlobalDocumentDB'
  properties: {
    consistencyPolicy: {
      defaultConsistencyLevel: 'Session'
    }
    locations: [
      {
        locationName: location
        failoverPriority: 0
        isZoneRedundant: false
      }
    ]
    databaseAccountOfferType: 'Standard'
  }
}

// Cosmos DB Database
resource cosmosDb 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases@2023-11-15' = {
  parent: cosmosDbAccount
  name: 'ConversationAnalytics'
  properties: {
    resource: {
      id: 'ConversationAnalytics'
    }
  }
}

// Cosmos DB Container
resource cosmosContainer 'Microsoft.DocumentDB/databaseAccounts/sqlDatabases/containers@2023-11-15' = {
  parent: cosmosDb
  name: 'CallLogs'
  properties: {
    resource: {
      id: 'CallLogs'
      partitionKey: {
        paths: [
          '/id'
        ]
        kind: 'Hash'
      }
    }
  }
}

// SQL Server
resource sqlServer 'Microsoft.Sql/servers@2023-05-01-preview' = {
  name: sqlServerName
  location: location
  tags: tags
  properties: {
    administratorLogin: sqlAdminUsername
    administratorLoginPassword: sqlAdminPassword
    version: '12.0'
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Enabled'
  }
}

// SQL Database
resource sqlDatabase 'Microsoft.Sql/servers/databases@2023-05-01-preview' = {
  parent: sqlServer
  name: sqlDatabaseName
  location: location
  tags: tags
  sku: {
    name: 'Basic'
    tier: 'Basic'
    capacity: 5
  }
  properties: {
    collation: 'SQL_Latin1_General_CP1_CI_AS'
    maxSizeBytes: 2147483648
  }
}

// SQL Firewall Rule - Allow Azure Services
resource sqlFirewallRule 'Microsoft.Sql/servers/firewallRules@2023-05-01-preview' = {
  parent: sqlServer
  name: 'AllowAzureServices'
  properties: {
    startIpAddress: '0.0.0.0'
    endIpAddress: '0.0.0.0'
  }
}

// Container App Environment
resource containerAppEnvironment 'Microsoft.App/managedEnvironments@2023-05-01' = {
  name: containerAppEnvName
  location: location
  tags: tags
  properties: {
    appLogsConfiguration: {
      destination: 'log-analytics'
      logAnalyticsConfiguration: {
        customerId: logAnalyticsWorkspace.properties.customerId
        sharedKey: logAnalyticsWorkspace.listKeys().primarySharedKey
      }
    }
  }
}

// Container App
resource containerApp 'Microsoft.App/containerApps@2023-05-01' = {
  name: containerAppName
  location: location
  tags: tags
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    managedEnvironmentId: containerAppEnvironment.id
    configuration: {
      activeRevisionsMode: 'Single'
      ingress: {
        external: true
        targetPort: 8000
        allowInsecure: false
        traffic: [
          {
            weight: 100
            latestRevision: true
          }
        ]
      }
      registries: [
        {
          server: containerRegistry.properties.loginServer
          username: containerRegistry.listCredentials().username
          passwordSecretRef: 'acr-password'
        }
      ]
      secrets: [
        {
          name: 'acr-password'
          value: containerRegistry.listCredentials().passwords[0].value
        }
        {
          name: 'azure-openai-api-key'
          value: azureOpenAIApiKey
        }
        {
          name: 'azure-search-api-key'
          value: searchService.listAdminKeys().primaryKey
        }
        {
          name: 'cosmos-connection-string'
          value: cosmosDbAccount.listConnectionStrings().connectionStrings[0].connectionString
        }
        {
          name: 'sql-connection-string'
          value: 'Server=tcp:${sqlServer.properties.fullyQualifiedDomainName},1433;Initial Catalog=${sqlDatabaseName};Persist Security Info=False;User ID=${sqlAdminUsername};Password=${sqlAdminPassword};MultipleActiveResultSets=False;Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;'
        }
      ]
    }
    template: {
      containers: [
        {
          name: 'voice-live-avatar'
          image: '${containerRegistry.properties.loginServer}/${appName}:${containerImageTag}'
          resources: {
            cpu: json('1.0')
            memory: '2Gi'
          }
          env: [
            {
              name: 'AZURE_OPENAI_ENDPOINT'
              value: azureOpenAIEndpoint
            }
            {
              name: 'AZURE_OPENAI_API_KEY'
              secretRef: 'azure-openai-api-key'
            }
            {
              name: 'AZURE_OPENAI_DEPLOYMENT_NAME'
              value: azureOpenAIDeploymentName
            }
            {
              name: 'VOICE_LIVE_MODEL'
              value: azureOpenAIDeploymentName
            }
            {
              name: 'AZURE_VOICE_LIVE_ENDPOINT'
              value: azureOpenAIEndpoint
            }
            {
              name: 'AZURE_SEARCH_ENDPOINT'
              value: 'https://${searchService.name}.search.windows.net'
            }
            {
              name: 'AZURE_SEARCH_API_KEY'
              secretRef: 'azure-search-api-key'
            }
            {
              name: 'AZURE_VOICE_AVATAR_ENABLED'
              value: 'true'
            }
            {
              name: 'AZURE_VOICE_AVATAR_CHARACTER'
              value: avatarCharacter
            }
            {
              name: 'AZURE_VOICE_AVATAR_STYLE'
              value: avatarStyle
            }
            {
              name: 'ecom_api_url'
              value: ecomApiUrl
            }
            {
              name: 'logic_app_url_shipment'
              value: logicAppUrlShipment
            }
            {
              name: 'logic_app_url_call_log'
              value: logicAppUrlCallLog
            }
            {
              name: 'COSMOS_CONNECTION_STRING'
              secretRef: 'cosmos-connection-string'
            }
            {
              name: 'SQL_CONNECTION_STRING'
              secretRef: 'sql-connection-string'
            }
          ]
          probes: [
            {
              type: 'Liveness'
              httpGet: {
                path: '/health'
                port: 8000
              }
              initialDelaySeconds: 30
              periodSeconds: 10
            }
            {
              type: 'Readiness'
              httpGet: {
                path: '/health'
                port: 8000
              }
              initialDelaySeconds: 5
              periodSeconds: 5
            }
          ]
        }
      ]
      scale: {
        minReplicas: minReplicas
        maxReplicas: maxReplicas
        rules: [
          {
            name: 'http-scaler'
            http: {
              metadata: {
                concurrentRequests: '10'
              }
            }
          }
        ]
      }
    }
  }
}

// ============================================================================
// OUTPUTS
// ============================================================================

@description('The URL of the deployed Container App')
output containerAppUrl string = 'https://${containerApp.properties.configuration.ingress.fqdn}'

@description('Container Registry login server')
output containerRegistryLoginServer string = containerRegistry.properties.loginServer

@description('Container Registry name')
output containerRegistryName string = containerRegistry.name

@description('Azure AI Search endpoint')
output searchServiceEndpoint string = 'https://${searchService.name}.search.windows.net'

@description('Cosmos DB endpoint')
output cosmosDbEndpoint string = cosmosDbAccount.properties.documentEndpoint

@description('SQL Server FQDN')
output sqlServerFqdn string = sqlServer.properties.fullyQualifiedDomainName

@description('Resource Group name')
output resourceGroupName string = resourceGroup().name

@description('Container App Environment name')
output containerAppEnvironmentName string = containerAppEnvironment.name

@description('Container App name')
output containerAppName string = containerApp.name

@description('Storage Account name')
output storageAccountName string = storageAccount.name
