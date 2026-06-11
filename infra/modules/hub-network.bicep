@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

// ── ハブ VNet ─────────────────────────────────────
// Azure Firewall Standard + Management IP が必要なため /26 × 2 を確保
resource hubVnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-hub-${env}'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.0.0.0/22'] }
    subnets: [
      {
        name: 'AzureFirewallSubnet'
        properties: { addressPrefix: '10.0.0.0/26' }
      }
      {
        name: 'AzureFirewallManagementSubnet'
        properties: { addressPrefix: '10.0.0.64/26' }
      }
    ]
  }
}

// ── 出力 ─────────────────────────────────────────
output hubVnetId string = hubVnet.id
output hubVnetName string = hubVnet.name
output azureFirewallSubnetId string = hubVnet.properties.subnets[0].id
output azureFirewallMgmtSubnetId string = hubVnet.properties.subnets[1].id
