@description('Hub VNet の名前')
param hubVnetName string

@description('スポーク VNet のリソース ID')
param spokeVnetId string

// ── 既存 Hub VNet への参照 ─────────────────────────
resource hubVnet 'Microsoft.Network/virtualNetworks@2023-11-01' existing = {
  name: hubVnetName
}

// ── VNet ピアリング: ハブ → スポーク ──────────────
resource peeringHubToSpoke 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: hubVnet
  name: 'peering-hub-to-spoke'
  properties: {
    remoteVirtualNetwork: { id: spokeVnetId }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    useRemoteGateways: false
  }
}
