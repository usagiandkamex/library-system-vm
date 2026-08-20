@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('アラート通知先メールアドレス')
param alertEmail string

@description('LAW 依存の監視リソース（DCR・アラートルール）をデプロイするか。フルスクラッチ Phase 1 では false を指定し、Phase 2 以降（LAW テーブル初期化完了後）で true にする。')
param deployDcr bool = true

// ── Log Analytics Workspace ───────────────────────
resource law 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'law-library-vmss-${env}'
  location: location
  properties: {
    sku: { name: 'PerGB2018' }
    retentionInDays: 30
    features: { enableLogAccessUsingOnlyResourcePermissions: true }
  }
}

// ── Application Insights ──────────────────────────
resource appInsights 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-library-vmss-${env}'
  location: location
  kind: 'web'
  properties: {
    Application_Type: 'web'
    WorkspaceResourceId: law.id
    IngestionMode: 'LogAnalytics'
    RetentionInDays: 30
  }
}

// ── Monitor Action Group ──────────────────────────
resource actionGroup 'Microsoft.Insights/actionGroups@2023-01-01' = {
  name: 'ag-library-vmss-${env}'
  location: 'global'
  properties: {
    groupShortName: 'lib${env}'
    enabled: true
    emailReceivers: [
      {
        name: 'ops-email'
        emailAddress: alertEmail
        useCommonAlertSchema: true
      }
    ]
  }
}

// ── VM ハートビートアラートルール（VM 停止検知） ──────
resource vmHeartbeatAlert 'Microsoft.Insights/scheduledQueryRules@2023-03-15-preview' = if (deployDcr) {
  dependsOn: [appInsights]
  name: 'alert-vm-heartbeat-${env}'
  location: location
  properties: {
    displayName: 'VM ハートビート断絶アラート'
    description: 'VM が 5 分以上ハートビートを送信していない場合に通知'
    enabled: true
    severity: 1
    evaluationFrequency: 'PT5M'
    windowSize: 'PT10M'
    scopes: [law.id]
    criteria: {
      allOf: [
        {
          query: 'Heartbeat | summarize LastCall = max(TimeGenerated) by Computer | where LastCall < ago(5m)'
          timeAggregation: 'Count'
          operator: 'GreaterThan'
          threshold: 0
          failingPeriods: {
            numberOfEvaluationPeriods: 1
            minFailingPeriodsToAlert: 1
          }
        }
      ]
    }
    actions: {
      actionGroups: [actionGroup.id]
    }
  }
}

// ── Data Collection Endpoint（AMA がデータを送信するエンドポイント） ──
// DCE を使用することで ODS チャネルの代わりに DCE 経由でデータを送信し、
// AstExtension 問題を回避してパフォーマンスカウンターを LAW に届ける
resource dce 'Microsoft.Insights/dataCollectionEndpoints@2022-06-01' = if (deployDcr) {
  name: 'dce-library-vmss-${env}'
  location: location
  properties: {
    networkAcls: {
      publicNetworkAccess: 'Enabled'
    }
  }
}

// ── Data Collection Rule（AMA がハートビートを LAW に送信するために必要） ──
// deployDcr=false（Phase 1）の場合はスキップし、Phase 2 以降（LAW 初期化完了後）で作成する
resource dcr 'Microsoft.Insights/dataCollectionRules@2022-06-01' = if (deployDcr) {
  dependsOn: [appInsights]
  name: 'dcr-library-vmss-${env}'
  location: location
  properties: {
    dataCollectionEndpointId: deployDcr ? dce.id : null
    dataSources: {
      performanceCounters: [
        {
          name: 'perfCounterDataSource'
          streams: ['Microsoft-Perf']
          samplingFrequencyInSeconds: 60
          counterSpecifiers: [
            '\\Processor(_Total)\\% Processor Time'
            '\\Memory\\Available MBytes'
            '\\LogicalDisk(_Total)\\% Free Space'
          ]
        }
      ]
      syslog: [
        {
          name: 'syslogDataSource'
          streams: ['Microsoft-Syslog']
          facilityNames: ['daemon', 'syslog']
          logLevels: ['Warning', 'Error', 'Critical']
        }
      ]
    }
    destinations: {
      logAnalytics: [
        {
          name: 'law-dest'
          workspaceResourceId: law.id
        }
      ]
    }
    dataFlows: [
      {
        streams: ['Microsoft-Perf', 'Microsoft-Syslog']
        destinations: ['law-dest']
      }
    ]
  }
}

// ── 出力 ─────────────────────────────────────────
output logAnalyticsWorkspaceId string = law.id
output appInsightsConnectionString string = appInsights.properties.ConnectionString
output appInsightsInstrumentationKey string = appInsights.properties.InstrumentationKey
output actionGroupId string = actionGroup.id
output dcrId string = deployDcr ? dcr.id : ''
output dceId string = deployDcr ? dce.id : ''
