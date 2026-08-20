@description('SRE Agent マネージドアイデンティティのプリンシパル ID')
param sreAgentPrincipalId string

@description('Key Vault 名（Key Vault Secrets User ロールの付与対象）')
param keyVaultName string

// ────────────────────────────────────────────────────────────────────────────
// 組み込みロール ID 定数
// ────────────────────────────────────────────────────────────────────────────
var monitoringReaderId        = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '43d0d8ad-25c7-4714-9337-8ba259a9fe05')
var readerId                  = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', 'acdd72a7-3385-48ef-bd42-f606fba81ae7')
var virtualMachineContributorId = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '9980e02c-c2be-4d73-94e8-173b1dc7cf3c')
var keyVaultSecretsUserId     = subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '4633458b-17de-408a-b874-0445c86b69e6')

// ────────────────────────────────────────────────────────────────────────────
// RG スコープのロール割り当て（3 本）
// このモジュールは rg-library-vmss-prod スコープでデプロイすること
// ────────────────────────────────────────────────────────────────────────────
resource monitoringReaderAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, sreAgentPrincipalId, monitoringReaderId)
  properties: {
    roleDefinitionId: monitoringReaderId
    principalId: sreAgentPrincipalId
    principalType: 'ServicePrincipal'
    description: 'SRE Agent: Log Analytics / Azure Monitor データ読み取り'
  }
}

resource readerAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, sreAgentPrincipalId, readerId)
  properties: {
    roleDefinitionId: readerId
    principalId: sreAgentPrincipalId
    principalType: 'ServicePrincipal'
    description: 'SRE Agent: リソース一覧・設定参照'
  }
}

resource vmContributorAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(resourceGroup().id, sreAgentPrincipalId, virtualMachineContributorId)
  properties: {
    roleDefinitionId: virtualMachineContributorId
    principalId: sreAgentPrincipalId
    principalType: 'ServicePrincipal'
    description: 'SRE Agent: VM / VMSS 操作（インシデント自動修復）'
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Key Vault スコープのロール割り当て（1 本）
// ────────────────────────────────────────────────────────────────────────────
resource keyVault 'Microsoft.KeyVault/vaults@2023-07-01' existing = {
  name: keyVaultName
}

resource kvSecretsUserAssignment 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(keyVault.id, sreAgentPrincipalId, keyVaultSecretsUserId)
  scope: keyVault
  properties: {
    roleDefinitionId: keyVaultSecretsUserId
    principalId: sreAgentPrincipalId
    principalType: 'ServicePrincipal'
    description: 'SRE Agent: Key Vault シークレット参照'
  }
}
