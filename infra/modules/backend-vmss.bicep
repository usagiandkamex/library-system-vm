@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('バックエンド VMSS を配置するサブネット ID')
param backendSubnetId string

@description('アーティファクト格納ストレージアカウント名')
param storageAccountName string

@description('Key Vault URI（JWT 署名鍵取得用）')
param keyVaultUri string

@description('Application Insights 接続文字列')
param appInsightsConnectionString string

@description('VMSS 管理ユーザーのパスワード')
@secure()
param adminPassword string

@description('DB プライマリ VM のプライベート IP アドレス')
param dbPrimaryIp string

// ── Internal Load Balancer ────────────────────────
resource internalLb 'Microsoft.Network/loadBalancers@2023-11-01' = {
  name: 'lb-backend-${env}'
  location: location
  sku: { name: 'Standard' }
  properties: {
    frontendIPConfigurations: [
      {
        name: 'backendFrontend'
        properties: {
          subnet: { id: backendSubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
    backendAddressPools: [
      { name: 'backendPool' }
    ]
    probes: [
      {
        name: 'healthProbe'
        properties: {
          protocol: 'Http'
          port: 8080
          requestPath: '/actuator/health'
          intervalInSeconds: 15
          numberOfProbes: 2
        }
      }
    ]
    loadBalancingRules: [
      {
        name: 'lbRule8080'
        properties: {
          protocol: 'Tcp'
          frontendPort: 8080
          backendPort: 8080
          frontendIPConfiguration: {
            id: resourceId('Microsoft.Network/loadBalancers/frontendIPConfigurations', 'lb-backend-${env}', 'backendFrontend')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'lb-backend-${env}', 'backendPool')
          }
          probe: {
            id: resourceId('Microsoft.Network/loadBalancers/probes', 'lb-backend-${env}', 'healthProbe')
          }
        }
      }
    ]
  }
}

// ── バックエンド VMSS ─────────────────────────────
resource backendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' = {
  name: 'vmss-backend-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  sku: {
    name: 'Standard_D2s_v3'
    tier: 'Standard'
    capacity: 2  // 最小 2 台（可用性保証）
  }
  properties: {
    upgradePolicy: { mode: 'Manual' }
    virtualMachineProfile: {
      storageProfile: {
        osDisk: {
          createOption: 'FromImage'
          managedDisk: { storageAccountType: 'Standard_LRS' }
        }
        imageReference: {
          publisher: 'Canonical'
          offer: '0001-com-ubuntu-server-jammy'
          sku: '22_04-lts-gen2'
          version: 'latest'
        }
      }
      osProfile: {
        computerNamePrefix: 'be'
        adminUsername: 'azureuser'
        adminPassword: adminPassword
        linuxConfiguration: {
          disablePasswordAuthentication: false
        }
        customData: base64(replace(replace(replace(replace(loadTextContent('../scripts/backend-cloud-init.yml'), 'STORAGE_ACCOUNT_NAME', storageAccountName), 'KV_URI', keyVaultUri), 'DB_PRIMARY_IP', dbPrimaryIp), 'APP_INSIGHTS_CONNECTION_STRING', appInsightsConnectionString))
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'beNic'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'beIpConfig'
                  properties: {
                    subnet: { id: backendSubnetId }
                    loadBalancerBackendAddressPools: [
                      {
                        id: resourceId('Microsoft.Network/loadBalancers/backendAddressPools', 'lb-backend-${env}', 'backendPool')
                      }
                    ]
                  }
                }
              ]
            }
          }
        ]
      }
      extensionProfile: {
        extensions: [
          {
            name: 'AzureMonitorLinuxAgent'
            properties: {
              publisher: 'Microsoft.Azure.Monitor'
              type: 'AzureMonitorLinuxAgent'
              typeHandlerVersion: '1.0'
              autoUpgradeMinorVersion: true
              settings: {}
            }
          }
        ]
      }
    }
    overprovision: false
  }
  dependsOn: [internalLb]
}

// ── 自動スケール設定 ───────────────────────────
resource autoscale 'Microsoft.Insights/autoscaleSettings@2022-10-01' = {
  name: 'autoscale-backend-${env}'
  location: location
  properties: {
    enabled: true
    targetResourceUri: backendVmss.id
    profiles: [
      {
        name: 'defaultProfile'
        capacity: { minimum: '2', maximum: '10', default: '2' }
        rules: [
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: backendVmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'GreaterThan'
              threshold: 70
            }
            scaleAction: {
              direction: 'Increase'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT5M'
            }
          }
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: backendVmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT5M'
              timeAggregation: 'Average'
              operator: 'LessThan'
              threshold: 30
            }
            scaleAction: {
              direction: 'Decrease'
              type: 'ChangeCount'
              value: '1'
              cooldown: 'PT10M'
            }
          }
        ]
      }
    ]
    predictiveAutoscalePolicy: {
      scaleMode: 'Enabled'
    }
  }
}

// ── 出力 ─────────────────────────────────────────
output internalLbId string = internalLb.id
output internalLbPrivateIp string = internalLb.properties.frontendIPConfigurations[0].properties.privateIPAddress
output backendVmssId string = backendVmss.id
output backendVmssPrincipalId string = backendVmss.identity.principalId
