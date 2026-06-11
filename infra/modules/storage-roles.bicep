@description('ストレージアカウント名')
param storageAccountName string

@description('バックエンド VMSS のシステム割り当てマネージド ID プリンシパル ID')
param backendVmssPrincipalId string

@description('フロントエンド VMSS のシステム割り当てマネージド ID プリンシパル ID')
param frontendVmssPrincipalId string

// Storage Blob Data Reader: 2a2b9908-6ea1-4ae2-8e65-a410df84e7d1
var storageBlobDataReaderRoleId = '2a2b9908-6ea1-4ae2-8e65-a410df84e7d1'

resource sa 'Microsoft.Storage/storageAccounts@2023-01-01' existing = {
  name: storageAccountName
}

// バックエンド VMSS → Storage Blob Data Reader
resource backendRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sa
  name: guid(sa.id, backendVmssPrincipalId, storageBlobDataReaderRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobDataReaderRoleId)
    principalId: backendVmssPrincipalId
    principalType: 'ServicePrincipal'
  }
}

// フロントエンド VMSS → Storage Blob Data Reader
resource frontendRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: sa
  name: guid(sa.id, frontendVmssPrincipalId, storageBlobDataReaderRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', storageBlobDataReaderRoleId)
    principalId: frontendVmssPrincipalId
    principalType: 'ServicePrincipal'
  }
}
