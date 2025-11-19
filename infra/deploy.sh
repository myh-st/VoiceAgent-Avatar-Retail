#!/bin/bash

# Azure Bicep Deployment Script for Voice Agent Avatar Retail
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Voice Agent Avatar - Azure Deployment${NC}"
echo -e "${GREEN}========================================${NC}"
echo ""

# Configuration
RESOURCE_GROUP="${RESOURCE_GROUP:-rg-voiceagent-dev}"
LOCATION="${LOCATION:-eastus2}"
DEPLOYMENT_NAME="voiceagent-$(date +%Y%m%d-%H%M%S)"

# Check if Azure CLI is installed
if ! command -v az &> /dev/null; then
    echo -e "${RED}Error: Azure CLI is not installed${NC}"
    echo "Please install from: https://docs.microsoft.com/en-us/cli/azure/install-azure-cli"
    exit 1
fi

# Check if logged in to Azure
echo -e "${YELLOW}Checking Azure CLI login status...${NC}"
if ! az account show &> /dev/null; then
    echo -e "${YELLOW}Not logged in. Please login to Azure...${NC}"
    az login
fi

# Display current subscription
SUBSCRIPTION_NAME=$(az account show --query name -o tsv)
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
echo -e "${GREEN}Current subscription:${NC} $SUBSCRIPTION_NAME ($SUBSCRIPTION_ID)"
echo ""

# Confirm deployment
read -p "Continue with deployment? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Deployment cancelled${NC}"
    exit 0
fi

# Check if resource group exists
echo -e "${YELLOW}Checking if resource group exists...${NC}"
if ! az group show --name "$RESOURCE_GROUP" &> /dev/null; then
    echo -e "${YELLOW}Creating resource group: $RESOURCE_GROUP${NC}"
    az group create \
        --name "$RESOURCE_GROUP" \
        --location "$LOCATION" \
        --tags "environment=dev" "application=VoiceAgent-Avatar-Retail" "managedBy=Bicep"
    echo -e "${GREEN}✓ Resource group created${NC}"
else
    echo -e "${GREEN}✓ Resource group already exists${NC}"
fi
echo ""

# Deploy Bicep template
echo -e "${YELLOW}Deploying infrastructure...${NC}"
echo -e "Deployment name: ${DEPLOYMENT_NAME}"
echo ""

cd "$(dirname "$0")"

az deployment group create \
    --name "$DEPLOYMENT_NAME" \
    --resource-group "$RESOURCE_GROUP" \
    --template-file main.bicep \
    --parameters main.parameters.json \
    --verbose

# Check deployment status
if [ $? -eq 0 ]; then
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN}✓ Deployment completed successfully!${NC}"
    echo -e "${GREEN}========================================${NC}"
    echo ""
    
    # Display outputs
    echo -e "${YELLOW}Deployment Outputs:${NC}"
    az deployment group show \
        --name "$DEPLOYMENT_NAME" \
        --resource-group "$RESOURCE_GROUP" \
        --query properties.outputs \
        --output table
    
    echo ""
    echo -e "${YELLOW}Next Steps:${NC}"
    echo "1. Build and push Docker image to Azure Container Registry"
    echo "2. Configure Azure AI Search index"
    echo "3. Deploy Logic Apps (if needed)"
    echo "4. Test the application"
    echo ""
    
    # Get Container App URL
    CONTAINER_APP_URL=$(az deployment group show \
        --name "$DEPLOYMENT_NAME" \
        --resource-group "$RESOURCE_GROUP" \
        --query properties.outputs.containerAppUrl.value -o tsv)
    
    echo -e "${GREEN}Application URL:${NC} $CONTAINER_APP_URL"
    echo ""
    
else
    echo ""
    echo -e "${RED}========================================${NC}"
    echo -e "${RED}✗ Deployment failed${NC}"
    echo -e "${RED}========================================${NC}"
    echo ""
    echo "Check the deployment logs for details:"
    echo "az deployment group show --name $DEPLOYMENT_NAME --resource-group $RESOURCE_GROUP"
    exit 1
fi
