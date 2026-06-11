@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('ハブ VNet リソース ID')
param hubVnetId string

@description('AzureFirewallSubnet リソース ID')
param azureFirewallSubnetId string

@description('AzureFirewallManagementSubnet リソース ID')
param azureFirewallMgmtSubnetId string

// ── ファイアウォール用パブリック IP（メイン） ───────────
resource fwPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-fw-${env}'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

// ── ファイアウォール用パブリック IP（管理） ───────────
resource fwMgmtPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-fw-mgmt-${env}'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

// ── Firewall Policy ───────────────────────────────
resource fwPolicy 'Microsoft.Network/firewallPolicies@2023-11-01' = {
  name: 'fwpol-library-${env}'
  location: location
  properties: {
    sku: { tier: 'Standard' }
    threatIntelMode: 'Alert'
  }
}

// ── Firewall Policy Rule Collection Group ─────────
resource ruleCollectionGroup 'Microsoft.Network/firewallPolicies/ruleCollectionGroups@2023-11-01' = {
  parent: fwPolicy
  name: 'DefaultNetworkRuleCollectionGroup'
  properties: {
    priority: 200
    ruleCollections: [
      {
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'AllowInboundHTTPS'
        priority: 100
        action: { type: 'Allow' }
        rules: [
          {
            ruleType: 'NetworkRule'
            name: 'AllowHTTPS'
            ipProtocols: ['TCP']
            sourceAddresses: ['*']
            destinationAddresses: ['*']
            destinationPorts: ['443']
          }
        ]
      }
      {
        // VMSS が apt-get でパッケージ（nginx 等）を取得するために HTTP(80) が必要。
        // ubuntu パッケージリポジトリ・Azure サービスは HTTP 80 を使用する。
        ruleCollectionType: 'FirewallPolicyFilterRuleCollection'
        name: 'AllowVmssAptOutbound'
        priority: 200
        action: { type: 'Allow' }
        rules: [
          {
            ruleType: 'NetworkRule'
            name: 'AllowHTTP'
            ipProtocols: ['TCP']
            sourceAddresses: ['10.1.0.0/16']  // スポーク VNet のみ
            destinationAddresses: ['*']
            destinationPorts: ['80']
          }
        ]
      }
    ]
  }
}

// ── Azure Firewall（Standard SKU） ──────────────
resource azFirewall 'Microsoft.Network/azureFirewalls@2023-11-01' = {
  name: 'fw-library-${env}'
  location: location
  properties: {
    sku: {
      name: 'AZFW_VNet'
      tier: 'Standard'
    }
    firewallPolicy: { id: fwPolicy.id }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: { id: azureFirewallSubnetId }
          publicIPAddress: { id: fwPip.id }
        }
      }
    ]
    managementIpConfiguration: {
      name: 'mgmtIpConfig'
      properties: {
        subnet: { id: azureFirewallMgmtSubnetId }
        publicIPAddress: { id: fwMgmtPip.id }
      }
    }
  }
  dependsOn: [ruleCollectionGroup]
}

// ── 出力 ─────────────────────────────────────────
output firewallId string = azFirewall.id
output firewallPrivateIp string = azFirewall.properties.ipConfigurations[0].properties.privateIPAddress
