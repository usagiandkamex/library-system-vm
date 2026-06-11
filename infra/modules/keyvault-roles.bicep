@description('Key Vault 名')
param keyVaultName string

@description('AGW User-Assigned Managed Identity のプリンシパル ID')
param agwIdentityPrincipalId string

@description('バックエンド VMSS のシステム割り当てマネージド ID プリンシパル ID')
param backendVmssPrincipalId string

// Key Vault Secrets User: 4633458b-17de-408a-b874-0445c86b69e6
var keyVaultSecretsUserRoleId = '4633458b-17de-408a-b874-0445c86b69e6'

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: keyVaultName
}

// AGW Managed Identity → Key Vault Secrets User（TLS 証明書参照）
resource agwKvRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: kv
  name: guid(kv.id, agwIdentityPrincipalId, keyVaultSecretsUserRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultSecretsUserRoleId)
    principalId: agwIdentityPrincipalId
    principalType: 'ServicePrincipal'
  }
}

// バックエンド VMSS → Key Vault Secrets User（JWT キー等参照）
resource backendKvRole 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: kv
  name: guid(kv.id, backendVmssPrincipalId, keyVaultSecretsUserRoleId)
  properties: {
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', keyVaultSecretsUserRoleId)
    principalId: backendVmssPrincipalId
    principalType: 'ServicePrincipal'
  }
}
