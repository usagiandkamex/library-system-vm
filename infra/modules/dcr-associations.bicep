@description('Data Collection Rule のリソース ID')
param dcrId string

@description('バックエンド VMSS 名')
param backendVmssName string

@description('フロントエンド VMSS 名')
param frontendVmssName string

@description('DB Primary VM 名')
param dbPrimaryVmName string

resource backendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' existing = {
  name: backendVmssName
}

resource frontendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' existing = {
  name: frontendVmssName
}

resource dbPrimaryVm 'Microsoft.Compute/virtualMachines@2023-09-01' existing = {
  name: dbPrimaryVmName
}

resource dcrAssocBackend 'Microsoft.Insights/dataCollectionRuleAssociations@2022-06-01' = {
  name: 'dcra-backend'
  scope: backendVmss
  properties: {
    dataCollectionRuleId: dcrId
  }
}

resource dcrAssocFrontend 'Microsoft.Insights/dataCollectionRuleAssociations@2022-06-01' = {
  name: 'dcra-frontend'
  scope: frontendVmss
  properties: {
    dataCollectionRuleId: dcrId
  }
}

resource dcrAssocDbPrimary 'Microsoft.Insights/dataCollectionRuleAssociations@2022-06-01' = {
  name: 'dcra-db-primary'
  scope: dbPrimaryVm
  properties: {
    dataCollectionRuleId: dcrId
  }
}
