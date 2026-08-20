@description('環境識別子（prod 等）')
param env string

@description('Application Insights のリソース ID')
param appInsightsId string

@description('Backend VMSS のリソース ID')
param backendVmssId string

@description('ag-library-vmss-prod のリソース ID')
param actionGroupId string

@description('静的アラート: API レスポンスタイムしきい値（ms）')
param staticResponseTimeThresholdMs int = 3000

@description('静的アラート: CPU しきい値（%）')
param staticCpuThresholdPercent int = 80

@description('静的アラート: 空きメモリ率しきい値（%）— これを下回ると発報')
param staticMemoryAvailablePercentThreshold int = 25

// ────────────────────────────────────────────────────────────────────────────
// 1. 動的しきい値アラート — API レスポンスタイム
//    NOTE: DynamicThresholdCriterion は複数条件ルール不可のため個別ルールとして定義
// ────────────────────────────────────────────────────────────────────────────
resource alertApiResponseDynamic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-api-response-dynamic-${env}'
  location: 'global'
  properties: {
    description: '[動的しきい値] API レスポンスタイム異常検知 (US6 デモ用)'
    severity: 4
    enabled: true
    scopes: [appInsightsId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'DynamicThresholdCriterion'
          name: 'HighResponseTime'
          metricName: 'requests/duration'
          metricNamespace: 'microsoft.insights/components'
          operator: 'GreaterThan'
          alertSensitivity: 'Medium'
          failingPeriods: {
            numberOfEvaluationPeriods: 4
            minFailingPeriodsToAlert: 3
          }
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 2. 動的しきい値アラート — CPU 使用率
// ────────────────────────────────────────────────────────────────────────────
resource alertCpuDynamic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-cpu-dynamic-${env}'
  location: 'global'
  properties: {
    description: '[動的しきい値] Backend VMSS CPU 使用率異常検知 (US8 クローズドループ用)'
    severity: 4
    enabled: true
    scopes: [backendVmssId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'DynamicThresholdCriterion'
          name: 'HighCpu'
          metricName: 'Percentage CPU'
          metricNamespace: 'microsoft.compute/virtualmachinescalesets'
          operator: 'GreaterThan'
          alertSensitivity: 'High'
          ignoreDataBefore: '2026-06-23T11:00:00.000Z'
          failingPeriods: {
            numberOfEvaluationPeriods: 4
            minFailingPeriodsToAlert: 2
          }
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 3. 静的しきい値アラート — API レスポンスタイム（比較用: US6 デモ）
// ────────────────────────────────────────────────────────────────────────────
resource alertApiResponseStatic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-api-response-static-${env}'
  location: 'global'
  properties: {
    description: '[静的しきい値] API レスポンスタイム比較用 (US6 デモ: 動的との差を見せるため)'
    severity: 3
    enabled: true
    scopes: [appInsightsId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'HighResponseTimeStatic'
          metricName: 'requests/duration'
          metricNamespace: 'microsoft.insights/components'
          operator: 'GreaterThan'
          threshold: staticResponseTimeThresholdMs
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 4. 静的しきい値アラート — CPU 使用率（比較用: US6 デモ）
// ────────────────────────────────────────────────────────────────────────────
resource alertCpuStatic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-cpu-static-${env}'
  location: 'global'
  properties: {
    description: '[静的しきい値] Backend VMSS CPU 比較用 (US6 デモ: 動的との差を見せるため)'
    severity: 3
    enabled: true
    scopes: [backendVmssId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'HighCpuStatic'
          metricName: 'Percentage CPU'
          metricNamespace: 'microsoft.compute/virtualmachinescalesets'
          operator: 'GreaterThan'
          threshold: staticCpuThresholdPercent
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 5. 動的しきい値アラート — メモリ使用率（空きメモリ率低下）
//    VMSS プラットフォームメトリクス Available Memory Percentage を使用（CPU と同方式）
// ────────────────────────────────────────────────────────────────────────────
resource alertMemoryDynamic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-memory-dynamic-${env}'
  location: 'global'
  properties: {
    description: '[動的しきい値] Backend VMSS メモリ使用率異常検知（空きメモリ率低下 / SRE Agent 連携用）'
    severity: 4
    enabled: true
    scopes: [backendVmssId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'DynamicThresholdCriterion'
          name: 'LowAvailableMemory'
          metricName: 'Available Memory Percentage'
          metricNamespace: 'microsoft.compute/virtualmachinescalesets'
          operator: 'LessThan'
          alertSensitivity: 'Medium'
          failingPeriods: {
            numberOfEvaluationPeriods: 4
            minFailingPeriodsToAlert: 3
          }
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 6. 静的しきい値アラート — メモリ使用率（比較用: US6 デモ）
// ────────────────────────────────────────────────────────────────────────────
resource alertMemoryStatic 'Microsoft.Insights/metricAlerts@2018-03-01' = {
  name: 'alert-memory-static-${env}'
  location: 'global'
  properties: {
    description: '[静的しきい値] Backend VMSS メモリ使用率比較用 (US6 デモ: 動的との差を見せるため)'
    severity: 3
    enabled: true
    scopes: [backendVmssId]
    evaluationFrequency: 'PT1M'
    windowSize: 'PT5M'
    criteria: {
      'odata.type': 'Microsoft.Azure.Monitor.MultipleResourceMultipleMetricCriteria'
      allOf: [
        {
          criterionType: 'StaticThresholdCriterion'
          name: 'LowAvailableMemoryStatic'
          metricName: 'Available Memory Percentage'
          metricNamespace: 'microsoft.compute/virtualmachinescalesets'
          operator: 'LessThan'
          threshold: staticMemoryAvailablePercentThreshold
          timeAggregation: 'Average'
        }
      ]
    }
    actions: [
      {
        actionGroupId: actionGroupId
      }
    ]
  }
}
