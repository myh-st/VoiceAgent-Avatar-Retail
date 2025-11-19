# Infrastructure as Code (IaC) - Bicep Templates

This directory contains Azure Bicep templates for deploying the Voice Agent Avatar Retail solution infrastructure.

## 📋 What Gets Deployed

The Bicep template (`main.bicep`) deploys the following Azure resources:

### Core Application Infrastructure
- **Azure Container Registry (ACR)** - Stores the containerized application
- **Azure Container Apps Environment** - Hosts the container application
- **Azure Container App** - Runs the Voice Agent Avatar application
- **Log Analytics Workspace** - Centralized logging and monitoring

### AI & Cognitive Services
- **Azure AI Search** - Knowledge base and semantic search for customer queries
- **Azure OpenAI** (configured via parameters) - GPT-4 Realtime Model and Voice Live API

### Data Storage
- **Azure Cosmos DB** - Stores conversation analysis and call logs
- **Azure SQL Database** - Stores order and shipment tracking data
- **Azure Storage Account** - Stores conversation logs and artifacts

### Additional Resources
- **SQL Server** - Database server for relational data
- **Network Security** - Firewall rules and secure connections

## 🚀 Deployment Options

### Option 1: Deploy to Azure Button (Recommended)

Click the "Deploy to Azure" button in the main README.md file, which will:
1. Open the Azure Portal
2. Pre-fill the deployment form with the Bicep template
3. Allow you to customize parameters
4. Deploy all resources with one click

### Option 2: Automated Script Deployment (Recommended for CLI)

Use the provided deployment script for a guided deployment experience:

```bash
cd infra

# Update main.parameters.json with your values first
# Then run:
./deploy.sh
```

The script will:
- Check Azure CLI installation and login status
- Create resource group if it doesn't exist
- Deploy the Bicep template with your parameters
- Display deployment outputs and next steps

### Option 3: Manual Azure CLI Deployment

#### Prerequisites
- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli) installed
- An active Azure subscription
- Appropriate permissions to create resources

#### Deployment Steps

1. **Login to Azure**
   ```bash
   az login
   ```

2. **Set your subscription** (if you have multiple)
   ```bash
   az account set --subscription "YOUR-SUBSCRIPTION-ID"
   ```

3. **Create a resource group**
   ```bash
   az group create \
     --name rg-voiceagent-dev \
     --location eastus2
   ```

4. **Update parameters file**
   
   Edit `main.parameters.json` and update the following required values:
   - `azureOpenAIEndpoint` - Your Azure OpenAI endpoint URL
   - `azureOpenAIApiKey` - Your Azure OpenAI API key
   - `sqlAdminPassword` - Strong password for SQL Server (min 8 chars, uppercase, lowercase, numbers, special chars)

5. **Deploy the template**
   ```bash
   cd infra
   az deployment group create \
     --resource-group rg-voiceagent-dev \
     --template-file main.bicep \
     --parameters main.parameters.json
   ```

6. **View deployment outputs**
   ```bash
   az deployment group show \
     --resource-group rg-voiceagent-dev \
     --name main \
     --query properties.outputs
   ```

### Option 4: PowerShell Deployment

```powershell
# Login to Azure
Connect-AzAccount

# Set subscription context
Set-AzContext -SubscriptionId "YOUR-SUBSCRIPTION-ID"

# Create resource group
New-AzResourceGroup -Name "rg-voiceagent-dev" -Location "eastus2"

# Deploy template
New-AzResourceGroupDeployment `
  -ResourceGroupName "rg-voiceagent-dev" `
  -TemplateFile "main.bicep" `
  -TemplateParameterFile "main.parameters.json"
```

## 🔧 Configuration Parameters

### Required Parameters
| Parameter | Description | Example |
|-----------|-------------|---------|
| `azureOpenAIEndpoint` | Azure OpenAI service endpoint | `https://myopenai.openai.azure.com/` |
| `azureOpenAIApiKey` | API key for Azure OpenAI | `abc123...` |
| `sqlAdminPassword` | SQL Server admin password | `MyP@ssw0rd!` |

### Optional Parameters
| Parameter | Description | Default |
|-----------|-------------|---------|
| `appName` | Application name prefix | `voiceagent` |
| `location` | Azure region | `eastus2` |
| `environment` | Environment (dev/staging/prod) | `dev` |
| `avatarCharacter` | Avatar character name | `lisa` |
| `avatarStyle` | Avatar style | `casual-sitting` |
| `searchServiceSku` | AI Search SKU | `basic` |
| `minReplicas` | Min container replicas | `1` |
| `maxReplicas` | Max container replicas | `10` |

## 📊 Deployment Outputs

After successful deployment, the template outputs:
- `containerAppUrl` - URL to access the application
- `containerRegistryLoginServer` - ACR login server
- `searchServiceEndpoint` - AI Search endpoint
- `cosmosDbEndpoint` - Cosmos DB endpoint
- `sqlServerFqdn` - SQL Server fully qualified domain name

## 🔄 Post-Deployment Steps

1. **Build and push the container image**
   ```bash
   # Get ACR login server from deployment outputs
   ACR_NAME=$(az deployment group show \
     --resource-group rg-voiceagent-dev \
     --name main \
     --query properties.outputs.containerRegistryName.value -o tsv)
   
   # Login to ACR
   az acr login --name $ACR_NAME
   
   # Build and push image
   docker build -t $ACR_NAME.azurecr.io/voiceagent:latest .
   docker push $ACR_NAME.azurecr.io/voiceagent:latest
   ```

2. **Configure AI Search Index**
   - Create a search index for your knowledge base
   - Configure semantic search if needed

3. **Deploy Logic Apps** (if using)
   - Deploy shipment processing Logic App
   - Deploy conversation analysis Logic App
   - Update `logicAppUrlShipment` and `logicAppUrlCallLog` parameters

4. **Configure SQL Database Schema**
   - Run database initialization scripts
   - Create necessary tables for orders and shipments

## 🗑️ Cleanup

To delete all deployed resources:

```bash
az group delete --name rg-voiceagent-dev --yes --no-wait
```

## 📖 Additional Resources

- [Azure Bicep Documentation](https://docs.microsoft.com/en-us/azure/azure-resource-manager/bicep/)
- [Azure Container Apps Documentation](https://docs.microsoft.com/en-us/azure/container-apps/)
- [Azure OpenAI Service Documentation](https://docs.microsoft.com/en-us/azure/ai-services/openai/)

## 🔒 Security Best Practices

1. **Never commit secrets to version control**
   - Use Azure Key Vault for sensitive values
   - Use parameter files with placeholders

2. **Use managed identities**
   - The container app is configured with system-assigned managed identity
   - Consider using it for Azure service authentication

3. **Network security**
   - Configure virtual networks for production
   - Restrict SQL Server firewall rules

4. **Monitor your deployment**
   - Review Log Analytics workspace
   - Set up alerts for critical metrics
