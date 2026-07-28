@description('デプロイリージョン')
param location string

@description('環境識別子（prod 等）')
@allowed(['prod', 'stg', 'dev'])
param env string

@description('Backend VMSS 名')
param backendVmssName string

@description('DB プライマリ VM 名')
param dbPrimaryVmName string

@description('Agent-Based Faults（CPU pressure / Network Delay）を有効化するか')
param enableAgentBasedFaults bool = false

@description('実験ターゲットにする VMSS インスタンス ID のリスト（例: [24,25]）。JSON 配列文字列形式。\n⚠ スケールアウト後は deploy-phase3-aiops.ps1 が自動取得。手動再デプロイ時は az vmss list-instances で現在の ID を確認すること。\n⚠ CPU 平均閾値アラート(80%)を超えるには全インスタンスを対象にする必要がある。')
param backendVmssInstanceIds string = '[0,1]'

// ────────────────────────────────────────────────────────────────────────────
// 既存リソース参照
// ────────────────────────────────────────────────────────────────────────────
resource backendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' existing = {
  name: backendVmssName
}

resource dbPrimaryVm 'Microsoft.Compute/virtualMachines@2023-09-01' existing = {
  name: dbPrimaryVmName
}

// ────────────────────────────────────────────────────────────────────────────
// ChaosLinuxAgent 認証用 user-assigned managed identity
// ────────────────────────────────────────────────────────────────────────────
// VMSS インスタンス上の ChaosAgent が IMDS でトークンを取得するために使用。
// デプロイ後に az vmss identity assign で backend VMSS に割り当てること（ガイド §3.5.1 参照）。
resource chaosAgentIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: 'id-chaos-agent-${env}'
  location: location
}

// ────────────────────────────────────────────────────────────────────────────
// Chaos Studio ターゲット登録
// ────────────────────────────────────────────────────────────────────────────

// Backend VMSS: Service-Direct ターゲット（VM 停止実験用）
resource backendVmssTarget 'Microsoft.Chaos/targets@2023-11-01' = {
  name: 'Microsoft-VirtualMachineScaleSet'
  scope: backendVmss
  properties: {}
}

// Backend VMSS: Agent-Based ターゲット（CPU pressure / Network Delay 用）
// NOTE: Microsoft-Agent ターゲットには VMSS のマネージドアイデンティティ指定が必要
// virtualMachineScaleSetInstances はターゲットプロパティに設定（セレクターフィルターは未サポート）
resource backendVmssAgentTarget 'Microsoft.Chaos/targets@2023-11-01' = if (enableAgentBasedFaults) {
  name: 'Microsoft-Agent'
  scope: backendVmss
  properties: {
    identities: [
      {
        type: 'AzureManagedIdentity'
        clientId: chaosAgentIdentity.properties.clientId
        tenantId: tenant().tenantId
      }
    ]
  }
  dependsOn: [backendVmssTarget]
}

// libssl1.1 の事前インストール（Ubuntu 22.04 対応）
// ChaosLinuxAgent 1.0.449 は libssl.so.1.1 に依存するが Ubuntu 22.04 では libssl.so.3 のみ提供される
// ADR-026 参照: Ubuntu 20.04 (Focal) アーカイブから libssl1.1 を取得してインストール
resource installLibssl11Extension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2023-09-01' = if (enableAgentBasedFaults) {
  parent: backendVmss
  name: 'InstallLibssl11'
  properties: {
    publisher: 'Microsoft.Azure.Extensions'
    type: 'CustomScript'
    typeHandlerVersion: '2.1'
    autoUpgradeMinorVersion: true
    suppressFailures: true
    settings: {
      // libssl1.1 + ChaosAgent 依存パッケージを事前インストール
      // stress-ng: CPU Pressure / Memory / Disk I/O フォルト実行に必要
      // iproute2 (tc+netem): Network Latency フォルト実行に必要
      // unzip: Chaos Agent の自己展開インストーラが必要
      script: base64('#!/bin/bash\nset -e\n# libssl1.1 install (Ubuntu 22.04 does not include it)\nif ! dpkg -l libssl1.1 2>/dev/null | grep -q "^ii"; then\n  wget -q "http://security.ubuntu.com/ubuntu/pool/main/o/openssl/libssl1.1_1.1.1f-1ubuntu2.24_amd64.deb" -O /tmp/libssl1.1.deb && dpkg -i /tmp/libssl1.1.deb && rm -f /tmp/libssl1.1.deb\nfi\nldconfig\n# Install Chaos Agent fault dependencies\nDEBIAN_FRONTEND=noninteractive apt-get install -y stress-ng iproute2 unzip 2>/dev/null || true\necho "Chaos dependencies installed: stress-ng=$(which stress-ng 2>/dev/null) tc=$(which tc 2>/dev/null)"')
    }
  }
}

// Chaos Studio Agent 拡張機能のインストール（Agent-Based Faults 実行に必要）
// suppressFailures: true — 拡張機能のタイムアウト時も VM 起動をブロックしない
// provisionAfterExtensions: InstallLibssl11 の完了後に実行（ADR-026）
// forceUpdateTag: 変更時に waagent が extension enable を強制再実行するためのタグ
resource chaosAgentExtension 'Microsoft.Compute/virtualMachineScaleSets/extensions@2023-09-01' = if (enableAgentBasedFaults) {
  parent: backendVmss
  name: 'ChaosAgent'
  properties: {
    publisher: 'Microsoft.Azure.Chaos'
    type: 'ChaosLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: false
    forceUpdateTag: 'v4'
    suppressFailures: true
    settings: {
      profile: backendVmssAgentTarget.properties.agentProfileId
      // ChaosLinuxAgent 1.0.449 は 'auth.msi.clientid' キーを期待する（ADR-026）
      // 'managedIdentityClientId' は認識されず "No auth identity found" エラーになる
      'auth.msi.clientid': chaosAgentIdentity.properties.clientId
    }
    provisionAfterExtensions: [
      'InstallLibssl11'
    ]
  }
  dependsOn: [backendVmssAgentTarget, installLibssl11Extension]
}

// Agent-Based Capabilities 登録（CPU Pressure / Network Latency）
resource capabilityCpuPressure 'Microsoft.Chaos/targets/capabilities@2023-11-01' = if (enableAgentBasedFaults) {
  parent: backendVmssAgentTarget
  name: 'CpuPressure-1.0'
}

resource capabilityNetworkLatency 'Microsoft.Chaos/targets/capabilities@2023-11-01' = if (enableAgentBasedFaults) {
  parent: backendVmssAgentTarget
  name: 'NetworkLatency-1.2'
}

resource capabilityMemoryPressure 'Microsoft.Chaos/targets/capabilities@2023-11-01' = if (enableAgentBasedFaults) {
  parent: backendVmssAgentTarget
  name: 'PhysicalMemoryPressure-1.0'
}

// DB プライマリ VM: Service-Direct ターゲット（VM 停止実験用）
resource dbPrimaryTarget 'Microsoft.Chaos/targets@2023-11-01' = {
  name: 'Microsoft-VirtualMachine'
  scope: dbPrimaryVm
  properties: {}
}

resource capabilityDbShutdown 'Microsoft.Chaos/targets/capabilities@2023-11-01' = {
  parent: dbPrimaryTarget
  name: 'Shutdown-1.0'
}

// Backend VMSS: Shutdown capability 登録（VM Stop 実験用）
resource capabilityVmssShutdown 'Microsoft.Chaos/targets/capabilities@2023-11-01' = {
  parent: backendVmssTarget
  name: 'Shutdown-1.0'
}

// ────────────────────────────────────────────────────────────────────────────
// 実験定義
// ────────────────────────────────────────────────────────────────────────────

// exp-backend-vm-stop — US1: バックエンド VMSS インスタンス停止（Service-Direct）
resource expBackendVmStop 'Microsoft.Chaos/experiments@2023-11-01' = {
  name: 'exp-backend-vm-stop-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'Stop one backend instance'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:virtualMachineScaleSet:shutdown/1.0'
                duration: 'PT15M'
                parameters: [
                  {
                    key: 'abruptShutdown'
                    value: 'false'
                  }
                  {
                    key: 'instances'
                    value: backendVmssInstanceIds
                  }
                ]
                selectorId: 'selector1'
              }
            ]
          }
        ]
      }
    ]
    selectors: [
      {
        type: 'List'
        id: 'selector1'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${backendVmss.id}/providers/Microsoft.Chaos/targets/Microsoft-VirtualMachineScaleSet'
          }
        ]
      }
    ]
  }
  dependsOn: [backendVmssTarget]
}

// exp-backend-cpu-pressure — US2: バックエンド VMSS CPU 高負荷（Agent-Based）
resource expBackendCpuPressure 'Microsoft.Chaos/experiments@2023-11-01' = if (enableAgentBasedFaults) {
  name: 'exp-backend-cpu-pressure-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'Apply CPU pressure'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:agent:cpuPressure/1.0'
                duration: 'PT10M'
                parameters: [
                  {
                    key: 'pressureLevel'
                    value: '95'
                  }
                  {
                    key: 'virtualMachineScaleSetInstances'
                    value: backendVmssInstanceIds
                  }
                ]
                selectorId: 'selector2'
              }
            ]
          }
        ]
      }
    ]
    selectors: [
      {
        type: 'List'
        id: 'selector2'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${backendVmss.id}/providers/Microsoft.Chaos/targets/Microsoft-Agent'
          }
        ]
      }
    ]
  }
  dependsOn: [backendVmssAgentTarget, capabilityCpuPressure]
}

// exp-backend-memory-pressure — US5: バックエンド VMSS メモリ高負荷（Agent-Based）
// alert-memory-dynamic-prod / alert-memory-static-prod（aiops-alert-rules.bicep）をトリガー
resource expBackendMemoryPressure 'Microsoft.Chaos/experiments@2023-11-01' = if (enableAgentBasedFaults) {
  name: 'exp-backend-memory-pressure-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'Apply memory pressure'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:agent:physicalMemoryPressure/1.0'
                duration: 'PT15M'
                parameters: [
                  {
                    key: 'pressureLevel'
                    value: '90'
                  }
                  {
                    key: 'virtualMachineScaleSetInstances'
                    value: backendVmssInstanceIds
                  }
                ]
                selectorId: 'selector5'
              }
            ]
          }
        ]
      }
    ]
    selectors: [
      {
        type: 'List'
        id: 'selector5'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${backendVmss.id}/providers/Microsoft.Chaos/targets/Microsoft-Agent'
          }
        ]
      }
    ]
  }
  dependsOn: [backendVmssAgentTarget, capabilityMemoryPressure]
}

// exp-api-network-delay — US6: バックエンド VMSS ネットワーク遅延（Agent-Based）
resource expApiNetworkDelay 'Microsoft.Chaos/experiments@2023-11-01' = if (enableAgentBasedFaults) {
  name: 'exp-api-network-delay-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'Apply network delay'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:agent:networkLatency/1.2'
                duration: 'PT10M'
                parameters: [
                  {
                    key: 'latencyInMilliseconds'
                    value: '2000'
                  }
                  {
                    key: 'destinationFilters'
                    value: '[{"address":"0.0.0.0","subnetMask":"0.0.0.0"}]'
                  }
                  {
                    key: 'virtualMachineScaleSetInstances'
                    value: backendVmssInstanceIds
                  }
                ]
                selectorId: 'selector3'
              }
            ]
          }
        ]
      }
    ]
    selectors: [
      {
        type: 'List'
        id: 'selector3'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${backendVmss.id}/providers/Microsoft.Chaos/targets/Microsoft-Agent'
          }
        ]
      }
    ]
  }
  dependsOn: [backendVmssAgentTarget, capabilityNetworkLatency]
}

// exp-db-primary-stop — US3: DB プライマリ VM 停止（Service-Direct）
resource expDbPrimaryStop 'Microsoft.Chaos/experiments@2023-11-01' = {
  name: 'exp-db-primary-stop-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    steps: [
      {
        name: 'Stop DB primary VM'
        branches: [
          {
            name: 'branch1'
            actions: [
              {
                type: 'continuous'
                name: 'urn:csci:microsoft:virtualMachine:shutdown/1.0'
                duration: 'PT15M'
                parameters: [
                  {
                    key: 'abruptShutdown'
                    value: 'false'
                  }
                ]
                selectorId: 'selector4'
              }
            ]
          }
        ]
      }
    ]
    selectors: [
      {
        type: 'List'
        id: 'selector4'
        targets: [
          {
            type: 'ChaosTarget'
            id: '${dbPrimaryVm.id}/providers/Microsoft.Chaos/targets/Microsoft-VirtualMachine'
          }
        ]
      }
    ]
  }
  dependsOn: [dbPrimaryTarget]
}

// ────────────────────────────────────────────────────────────────────────────
// 出力
// ────────────────────────────────────────────────────────────────────────────
// Chaos Agent MSI のリソース ID を出力（VMSS への identity assign に使用）
output chaosAgentIdentityResourceId string = chaosAgentIdentity.id
output chaosAgentIdentityClientId string = chaosAgentIdentity.properties.clientId
