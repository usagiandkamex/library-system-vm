@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

// Storage account 名は 3-24 文字の小文字英数字のみ。uniqueString で一意化
var storageAccountName = 'stlibrary${uniqueString(resourceGroup().id, env)}'

// ── ストレージアカウント ───────────────────────────
resource sa 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: storageAccountName
  location: location
  kind: 'StorageV2'
  sku: { name: 'Standard_LRS' }
  properties: {
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    // プライベートエンドポイント経由でアクセスするため公開アクセスを無効化（Azure Policy とも一致）
    publicNetworkAccess: 'Disabled'
  }
}

resource blobService 'Microsoft.Storage/storageAccounts/blobServices@2023-01-01' = {
  parent: sa
  name: 'default'
}

// バックエンド JAR 格納用コンテナ
resource backendContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'backend-artifacts'
  properties: { publicAccess: 'None' }
}

// フロントエンドビルド成果物格納用コンテナ
resource frontendContainer 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-01-01' = {
  parent: blobService
  name: 'frontend-artifacts'
  properties: { publicAccess: 'None' }
}

output storageAccountName string = sa.name
output storageAccountId string = sa.id
