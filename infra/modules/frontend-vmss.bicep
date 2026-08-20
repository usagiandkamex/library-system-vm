@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('フロントエンド VMSS を配置するサブネット ID')
param frontendSubnetId string

@description('Application Gateway を配置するサブネット ID')
param appGatewaySubnetId string

@description('アーティファクト格納ストレージアカウント名')
param storageAccountName string

@description('バックエンド内部 LB のプライベート IP（nginx リバースプロキシ先）')
param backendLbIp string

@description('VMSS 管理ユーザーのパスワード')
@secure()
param adminPassword string

@description('Key Vault の TLS 証明書シークレット ID（バージョンなし）。空文字の場合は HTTP のみで動作する。')
param tlsCertSecretId string = ''

// HTTPS を有効化するかどうか（tlsCertSecretId が設定されている場合のみ）
var enableHttps = !empty(tlsCertSecretId)

// ── AGW 用 User-Assigned Managed Identity ────────
resource agwIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-agw-${env}'
  location: location
}

// ── Application Gateway パブリック IP ───────────
resource agwPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-agw-${env}'
  location: location
  sku: { name: 'Standard' }
  properties: { publicIPAllocationMethod: 'Static' }
}

// ── Application Gateway（HTTP→HTTPS リダイレクト, FR-010準拠） ──
resource appGateway 'Microsoft.Network/applicationGateways@2023-11-01' = {
  name: 'agw-library-vmss-${env}'
  location: location
  identity: {
    type: 'UserAssigned'
    userAssignedIdentities: {
      '${agwIdentity.id}': {}
    }
  }
  properties: {
    sku: {
      name: 'Standard_v2'
      tier: 'Standard_v2'
      capacity: 2
    }
    sslCertificates: enableHttps ? [
      {
        name: 'agwTlsCert'
        properties: {
          keyVaultSecretId: tlsCertSecretId
        }
      }
    ] : []
    gatewayIPConfigurations: [
      {
        name: 'agwIpConfig'
        properties: { subnet: { id: appGatewaySubnetId } }
      }
    ]
    frontendIPConfigurations: [
      {
        name: 'appGwPublicFrontendIp'
        properties: { publicIPAddress: { id: agwPip.id } }
      }
    ]
    frontendPorts: [
      { name: 'port80',  properties: { port: 80 } }
      { name: 'port443', properties: { port: 443 } }
    ]
    backendAddressPools: [
      { name: 'frontendVmssPool', properties: {} }
    ]
    backendHttpSettingsCollection: [
      {
        name: 'httpSetting'
        properties: {
          port: 80
          protocol: 'Http'
          cookieBasedAffinity: 'Disabled'
          requestTimeout: 30
        }
      }
    ]
    httpListeners: concat(
      [
        {
          name: 'httpListener'
          properties: {
            frontendIPConfiguration: {
              id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', 'agw-library-vmss-${env}', 'appGwPublicFrontendIp')
            }
            frontendPort: {
              id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', 'agw-library-vmss-${env}', 'port80')
            }
            protocol: 'Http'
          }
        }
      ],
      enableHttps ? [
        {
          name: 'httpsListener'
          properties: {
            frontendIPConfiguration: {
              id: resourceId('Microsoft.Network/applicationGateways/frontendIPConfigurations', 'agw-library-vmss-${env}', 'appGwPublicFrontendIp')
            }
            frontendPort: {
              id: resourceId('Microsoft.Network/applicationGateways/frontendPorts', 'agw-library-vmss-${env}', 'port443')
            }
            protocol: 'Https'
            sslCertificate: {
              id: resourceId('Microsoft.Network/applicationGateways/sslCertificates', 'agw-library-vmss-${env}', 'agwTlsCert')
            }
          }
        }
      ] : []
    )
    redirectConfigurations: enableHttps ? [
      {
        name: 'httpToHttpsRedirect'
        properties: {
          redirectType: 'Permanent'
          targetListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', 'agw-library-vmss-${env}', 'httpsListener')
          }
          includePath: true
          includeQueryString: true
        }
      }
    ] : []
    requestRoutingRules: enableHttps ? [
      {
        name: 'httpRedirectRule'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', 'agw-library-vmss-${env}', 'httpListener')
          }
          redirectConfiguration: {
            id: resourceId('Microsoft.Network/applicationGateways/redirectConfigurations', 'agw-library-vmss-${env}', 'httpToHttpsRedirect')
          }
        }
      }
      {
        name: 'httpsForwardRule'
        properties: {
          ruleType: 'Basic'
          priority: 200
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', 'agw-library-vmss-${env}', 'httpsListener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', 'agw-library-vmss-${env}', 'frontendVmssPool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', 'agw-library-vmss-${env}', 'httpSetting')
          }
        }
      }
    ] : [
      {
        name: 'httpForwardRule'
        properties: {
          ruleType: 'Basic'
          priority: 100
          httpListener: {
            id: resourceId('Microsoft.Network/applicationGateways/httpListeners', 'agw-library-vmss-${env}', 'httpListener')
          }
          backendAddressPool: {
            id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', 'agw-library-vmss-${env}', 'frontendVmssPool')
          }
          backendHttpSettings: {
            id: resourceId('Microsoft.Network/applicationGateways/backendHttpSettingsCollection', 'agw-library-vmss-${env}', 'httpSetting')
          }
        }
      }
    ]
  }
}

// ── フロントエンド VMSS ──────────────────────────
resource frontendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' = {
  name: 'vmss-frontend-${env}'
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
    upgradePolicy: {
      mode: 'Rolling'
      rollingUpgradePolicy: {
        // 一度に最大 50% のインスタンスを更新（2 台構成では 1 台ずつ）
        maxBatchInstancePercent: 50
        // 更新中に不健全なインスタンスが 50% を超えたらロールバック
        // ※ maxBatchInstancePercent 以上の値が必要
        maxUnhealthyInstancePercent: 50
        maxUnhealthyUpgradedInstancePercent: 50
        // バッチ間の待機時間（0 秒 = ヘルスチェック OK 次第すぐ次バッチへ）
        pauseTimeBetweenBatches: 'PT0S'
      }
    }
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
        computerNamePrefix: 'fe'
        adminUsername: 'azureuser'
        adminPassword: adminPassword
        linuxConfiguration: {
          disablePasswordAuthentication: false
        }
        customData: base64(replace(replace(loadTextContent('../scripts/frontend-cloud-init.yml'), 'STORAGE_ACCOUNT_NAME', storageAccountName), 'BACKEND_LB_IP', backendLbIp))
      }
      networkProfile: {
        networkInterfaceConfigurations: [
          {
            name: 'feNic'
            properties: {
              primary: true
              ipConfigurations: [
                {
                  name: 'feIpConfig'
                  properties: {
                    subnet: { id: frontendSubnetId }
                    applicationGatewayBackendAddressPools: [
                      {
                        id: resourceId('Microsoft.Network/applicationGateways/backendAddressPools', 'agw-library-vmss-${env}', 'frontendVmssPool')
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
          {
            // Rolling upgrade が「インスタンスが健全か」を判断するために必要
            // nginx が port 80 でレスポンスを返せば Healthy と判定される
            name: 'ApplicationHealthExtension'
            properties: {
              publisher: 'Microsoft.ManagedServices'
              type: 'ApplicationHealthLinux'
              typeHandlerVersion: '1.0'
              autoUpgradeMinorVersion: true
              settings: {
                protocol: 'http'
                port: 80
                requestPath: '/'
                intervalInSeconds: 10
                numberOfProbes: 2
              }
            }
          }
        ]
      }
    }
    overprovision: false
  }
  dependsOn: [appGateway]
}

// ── 自動スケール設定 ───────────────────────────
resource autoscale 'Microsoft.Insights/autoscaleSettings@2022-10-01' = {
  name: 'autoscale-frontend-${env}'
  location: location
  properties: {
    enabled: true
    targetResourceUri: frontendVmss.id
    profiles: [
      {
        name: 'defaultProfile'
        capacity: { minimum: '2', maximum: '10', default: '2' }
        rules: [
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: frontendVmss.id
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
              metricResourceUri: frontendVmss.id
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
output appGatewayId string = appGateway.id
output frontendVmssId string = frontendVmss.id
output agwIdentityPrincipalId string = agwIdentity.properties.principalId
output frontendVmssPrincipalId string = frontendVmss.identity.principalId
output appGatewayPublicIp string = agwPip.properties.ipAddress
