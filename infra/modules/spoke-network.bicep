@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('ハブ VNet リソース ID（VNet ピアリング用）')
param hubVnetId string

@description('Azure Firewall のプライベート IP（UDR の next hop）')
param firewallPrivateIp string

// ── NSG: Application Gateway サブネット ───────────
// インターネット向けポートと AGW V2 管理ポートのみ許可
resource appGatewayNsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-appgateway-${env}'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowHTTPS'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '443'
        }
      }
      {
        name: 'AllowHTTP'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '80'
        }
      }
      {
        // Application Gateway V2 の管理トラフィック（必須）
        name: 'AllowAppGatewayManagement'
        properties: {
          priority: 120
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'GatewayManager'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '65200-65535'
        }
      }
      {
        // Azure Load Balancer のヘルスプローブ（必須）
        name: 'AllowAzureLoadBalancer'
        properties: {
          priority: 130
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// ── NSG: フロントエンドサブネット ──────────────────
// インターネットから直接アクセス不可。AGW サブネット経由のみ許可
resource frontendNsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-frontend-${env}'
  location: location
  properties: {
    securityRules: [
      {
        // Application Gateway → VMSS バックエンドへの HTTP ヘルスプローブ・転送
        name: 'AllowFromAppGatewaySubnet'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.1.3.0/24'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '80'
        }
      }
      {
        // Azure Load Balancer のヘルスプローブ（必須）
        name: 'AllowAzureLoadBalancer'
        properties: {
          priority: 110
          direction: 'Inbound'
          access: 'Allow'
          protocol: '*'
          sourceAddressPrefix: 'AzureLoadBalancer'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// ── NSG: バックエンドサブネット ────────────────────
resource backendNsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-backend-${env}'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowFromFrontend'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.1.0.0/24'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '8080'
        }
      }
    ]
  }
}

// ── NSG: DB サブネット ─────────────────────────────
resource dbNsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-db-${env}'
  location: location
  properties: {
    securityRules: [
      {
        name: 'AllowFromBackend'
        properties: {
          priority: 100
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.1.1.0/24'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '5432'
        }
      }
      {
        name: 'DenyAllInbound'
        properties: {
          priority: 4000
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: '*'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '*'
        }
      }
    ]
  }
}

// ── UDR: スポーク → ファイアウォール経由 ──────────
resource udr 'Microsoft.Network/routeTables@2023-11-01' = {
  name: 'rt-spoke-${env}'
  location: location
  properties: {
    disableBgpRoutePropagation: true
    routes: [
      {
        name: 'DefaultViaFirewall'
        properties: {
          addressPrefix: '0.0.0.0/0'
          nextHopType: 'VirtualAppliance'
          nextHopIpAddress: firewallPrivateIp
        }
      }
      {
        // Application Gateway サブネット宛ての返答パケットは Firewall を経由しない
        // （非対称ルーティング防止）
        name: 'AppGatewaySubnetLocal'
        properties: {
          addressPrefix: '10.1.3.0/24'
          nextHopType: 'VnetLocal'
        }
      }
    ]
  }
}

// ── スポーク VNet ─────────────────────────────────
resource spokeVnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-spoke-${env}'
  location: location
  properties: {
    addressSpace: { addressPrefixes: ['10.1.0.0/20'] }
    subnets: [
      {
        name: 'snet-frontend'
        properties: {
          addressPrefix: '10.1.0.0/24'
          networkSecurityGroup: { id: frontendNsg.id }
          routeTable: { id: udr.id }
        }
      }
      {
        name: 'snet-appgateway'
        properties: {
          addressPrefix: '10.1.3.0/24'
          networkSecurityGroup: { id: appGatewayNsg.id }
        }
      }
      {
        name: 'snet-backend'
        properties: {
          addressPrefix: '10.1.1.0/24'
          networkSecurityGroup: { id: backendNsg.id }
          routeTable: { id: udr.id }
          serviceEndpoints: [
            { service: 'Microsoft.KeyVault' }
          ]
        }
      }
      {
        name: 'snet-db'
        properties: {
          addressPrefix: '10.1.2.0/24'
          networkSecurityGroup: { id: dbNsg.id }
          routeTable: { id: udr.id }
        }
      }
      {
        name: 'snet-privatelink'
        properties: {
          addressPrefix: '10.1.4.0/24'
          networkSecurityGroup: { id: backendNsg.id }
          // プライベートエンドポイントのため NW ポリシーを無効化
          privateEndpointNetworkPolicies: 'Disabled'
        }
      }
    ]
  }
}

// ── VNet ピアリング: スポーク → ハブ ──────────────
resource peeringSpokeToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: spokeVnet
  name: 'peering-spoke-to-hub'
  properties: {
    remoteVirtualNetwork: { id: hubVnetId }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
    useRemoteGateways: false
  }
}

// ── 出力 ─────────────────────────────────────────
// 注意: subnets[インデックス] は既存 VNet のサブネット展開順序に依存するため
//       resourceId() で名前指定して取得する（インデックスずれ防止）
output spokeVnetId string = spokeVnet.id
output frontendSubnetId string = resourceId('Microsoft.Network/virtualNetworks/subnets', spokeVnet.name, 'snet-frontend')
output appGatewaySubnetId string = resourceId('Microsoft.Network/virtualNetworks/subnets', spokeVnet.name, 'snet-appgateway')
output backendSubnetId string = resourceId('Microsoft.Network/virtualNetworks/subnets', spokeVnet.name, 'snet-backend')
output dbSubnetId string = resourceId('Microsoft.Network/virtualNetworks/subnets', spokeVnet.name, 'snet-db')
output privateLinkSubnetId string = resourceId('Microsoft.Network/virtualNetworks/subnets', spokeVnet.name, 'snet-privatelink')
