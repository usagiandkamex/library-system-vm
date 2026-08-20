targetScope = 'subscription'

@description('デプロイ対象のリージョン')
param location string = 'japaneast'

@description('環境識別子（dev, prod 等）')
param env string = 'dev'

@description('アラート通知先メールアドレス')
param alertEmail string

@description('Key Vault に格納する JWT 署名鍵（デプロイ時に指定）')
@secure()
param jwtSigningKey string

@description('PostgreSQL 管理ユーザーパスワード')
@secure()
param dbAdminPassword string

@description('VMSS 管理ユーザー（azureuser）のパスワード')
@secure()
param vmssAdminPassword string

@description('AGW TLS 証明書シークレット ID（バージョンなし URI）。空の場合は HTTP のみで AGW を構成する。')
param tlsCertSecretId string = ''

@description('DB VM をデプロイするかどうか。既存 VM がある場合は false を指定（customData 変更不可のため）。')
param deployDbVms bool = true

@description('前回の DB プライマリ VM のプライベート IP（deployDbVms=false の場合のみ使用）')
param existingDbPrimaryIp string = '10.1.2.5'

@description('Key Vault 名のシード値。フルスクラッチ再デプロイ時に同名 KV がソフトデリート状態で残っている場合でも新しい名前が生成される。デフォルトはデプロイ時のタイムスタンプが自動適用される。')
param kvNameSeed string = utcNow()

@description('LAW 依存の監視リソース（DCR・アラートルール）をデプロイするか。Phase 1（フルスクラッチ）では false を指定し、Phase 2 以降では true（デフォルト）を使用する。')
param deployDcr bool = true

// ─── リソースグループ ─────────────────────────────
resource rg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: 'rg-library-vmss-${env}'
  location: location
}

// ─── Key Vault ────────────────────────────────────
module keyvault 'modules/keyvault.bicep' = {
  name: 'keyvault'
  scope: rg
  params: {
    location: location
    env: env
    jwtSigningKey: jwtSigningKey
    dbAdminPassword: dbAdminPassword
    backendSubnetId: spokeNetwork.outputs.backendSubnetId
    kvNameSeed: kvNameSeed
  }
}

// ─── 監視基盤 ──────────────────────────────────────
module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring'
  scope: rg
  params: {
    location: location
    env: env
    alertEmail: alertEmail
    deployDcr: deployDcr
  }
}

// ─── ハブ VNet ────────────────────────────────────
module hubNetwork 'modules/hub-network.bicep' = {
  name: 'hub-network'
  scope: rg
  params: {
    location: location
    env: env
  }
}

// ─── Azure Firewall ───────────────────────────────
module firewall 'modules/firewall.bicep' = {
  name: 'firewall'
  scope: rg
  params: {
    location: location
    env: env
    hubVnetId: hubNetwork.outputs.hubVnetId
    azureFirewallSubnetId: hubNetwork.outputs.azureFirewallSubnetId
    azureFirewallMgmtSubnetId: hubNetwork.outputs.azureFirewallMgmtSubnetId
  }
}

// ─── スポーク VNet ────────────────────────────────
module spokeNetwork 'modules/spoke-network.bicep' = {
  name: 'spoke-network'
  scope: rg
  params: {
    location: location
    env: env
    hubVnetId: hubNetwork.outputs.hubVnetId
    firewallPrivateIp: firewall.outputs.firewallPrivateIp
  }
}

// ─── Hub → Spoke VNet ピアリング ──────────────────
module hubSpokePeering 'modules/hub-spoke-peering.bicep' = {
  name: 'hub-spoke-peering'
  scope: rg
  params: {
    hubVnetName: hubNetwork.outputs.hubVnetName
    spokeVnetId: spokeNetwork.outputs.spokeVnetId
  }
}

// ─── アーティファクト用ストレージ ────────────────────
module storage 'modules/storage.bicep' = {
  name: 'storage'
  scope: rg
  params: {
    location: location
    env: env
  }
}
// ─── プライベートエンドポイント（KV / ストレージ）─────
// VMSS の cloud-init が publicNetworkAccess=Disabled の KV / ストレージに
// VNet 経由で到達できるようにする（スケールアウト/コールドスタート対応）
module privateEndpoints 'modules/private-endpoints.bicep' = {
  name: 'private-endpoints'
  scope: rg
  params: {
    location: location
    env: env
    spokeVnetId: spokeNetwork.outputs.spokeVnetId
    privateLinkSubnetId: spokeNetwork.outputs.privateLinkSubnetId
    keyVaultId: keyvault.outputs.keyVaultId
    storageAccountId: storage.outputs.storageAccountId
  }
}// ─── バックエンド VMSS + Internal LB ─────────────
module backendVmss 'modules/backend-vmss.bicep' = {
  name: 'backend-vmss'
  scope: rg
  params: {
    location: location
    env: env
    backendSubnetId: spokeNetwork.outputs.backendSubnetId
    storageAccountName: storage.outputs.storageAccountName
    keyVaultUri: keyvault.outputs.keyVaultUri
    appInsightsConnectionString: monitoring.outputs.appInsightsConnectionString
    adminPassword: vmssAdminPassword
    dbPrimaryIp: deployDbVms ? dbVms.outputs.dbPrimaryPrivateIp : existingDbPrimaryIp
  }
  // PE / プライベート DNS が整う前に起動しないよう依存を強制
  dependsOn: [
    privateEndpoints
  ]
}

// ─── フロントエンド VMSS + App Gateway ────────────
module frontendVmss 'modules/frontend-vmss.bicep' = {
  name: 'frontend-vmss'
  scope: rg
  params: {
    location: location
    env: env
    frontendSubnetId: spokeNetwork.outputs.frontendSubnetId
    appGatewaySubnetId: spokeNetwork.outputs.appGatewaySubnetId
    storageAccountName: storage.outputs.storageAccountName
    backendLbIp: backendVmss.outputs.internalLbPrivateIp
    adminPassword: vmssAdminPassword
    tlsCertSecretId: tlsCertSecretId
  }  // PE / プライベート DNS が整う前に起動しないよう依存を強制
  dependsOn: [
    privateEndpoints
  ]}

// ─── DB VM（primary / replica）──────────────────
// deployDbVms=false の場合はスキップ（既存 VM の customData は変更不可）
module dbVms 'modules/db-vms.bicep' = if (deployDbVms) {
  name: 'db-vms'
  scope: rg
  params: {
    location: location
    env: env
    dbSubnetId: spokeNetwork.outputs.dbSubnetId
    dbAdminPassword: dbAdminPassword
  }
}

// ─── VMSS マネージド ID → ストレージのロール割り当て ──────
module storageRoles 'modules/storage-roles.bicep' = {
  name: 'storage-roles'
  scope: rg
  params: {
    storageAccountName: storage.outputs.storageAccountName
    backendVmssPrincipalId: backendVmss.outputs.backendVmssPrincipalId
    frontendVmssPrincipalId: frontendVmss.outputs.frontendVmssPrincipalId
  }
}

// ─── Key Vault ロール割り当て（AGW + バックエンド VMSS） ──
module kvRoles 'modules/keyvault-roles.bicep' = {
  name: 'keyvault-roles'
  scope: rg
  params: {
    keyVaultName: keyvault.outputs.keyVaultName
    agwIdentityPrincipalId: frontendVmss.outputs.agwIdentityPrincipalId
    backendVmssPrincipalId: backendVmss.outputs.backendVmssPrincipalId
  }
}

// ─── DCR 関連付け（AMA → Log Analytics Workspace） ──
// DCR は monitoring モジュールで作成し、各 VMSS / VM モジュールに dcrId を渡して内部で関連付ける
module dcrRoles 'modules/dcr-associations.bicep' = if (deployDcr) {
  name: 'dcr-associations'
  scope: rg
  params: {
    dcrId: monitoring.outputs.dcrId
    backendVmssName: 'vmss-backend-${env}'
    frontendVmssName: 'vmss-frontend-${env}'
    dbPrimaryVmName: 'vm-db-primary-${env}'
  }
  dependsOn: [
    frontendVmss
    backendVmss
    dbVms
  ]
}
