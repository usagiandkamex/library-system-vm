@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('JWT 署名鍵（Key Vault シークレットとして保存）')
@secure()
param jwtSigningKey string

@description('DB 管理ユーザーパスワード（Key Vault シークレットとして保存）')
@secure()
param dbAdminPassword string

@description('バックエンドサブネット リソース ID（KV ネットワーク ACL 許可用）')
param backendSubnetId string

@description('Key Vault 名のシード値（uniqueString の第2引数として使用）')
param kvNameSeed string

// ── Key Vault ────────────────────────────────────
resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-${env}-${take(uniqueString(resourceGroup().id, kvNameSeed), 8)}'
  location: location
  properties: {
    sku: {
      family: 'A'
      name: 'standard'
    }
    tenantId: subscription().tenantId
    enableRbacAuthorization: true
    enableSoftDelete: true
    softDeleteRetentionInDays: 90
    // プライベートエンドポイント経由でアクセスするため公開アクセスを無効化（Azure Policy とも一致）
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      bypass: 'AzureServices'
      defaultAction: 'Deny'
      virtualNetworkRules: [
        {
          id: backendSubnetId
          ignoreMissingVnetServiceEndpoint: false
        }
      ]
      ipRules: []
    }
  }
}

// ── シークレット ──────────────────────────────────
resource jwtSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: kv
  name: 'jwt-signing-key'
  properties: {
    value: jwtSigningKey
    attributes: { enabled: true }
  }
}

resource dbPasswordSecret 'Microsoft.KeyVault/vaults/secrets@2023-07-01' = {
  parent: kv
  name: 'db-admin-password'
  properties: {
    value: dbAdminPassword
    attributes: { enabled: true }
  }
}

// ── 出力 ─────────────────────────────────────────
output keyVaultId string = kv.id
output keyVaultUri string = kv.properties.vaultUri
output keyVaultName string = kv.name
