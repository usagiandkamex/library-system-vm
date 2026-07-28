@description('Backend VMSS 名')
param backendVmssName string

@description('デプロイリージョン')
param location string

@description('環境識別子（prod 等）')
param env string

@description('予測オートスケールモード: ForecastOnly（観測のみ）または Enabled（実際にスケール）')
@allowed(['ForecastOnly', 'Enabled'])
param scaleMode string = 'ForecastOnly'

@description('最小インスタンス数')
param minInstances int = 2

@description('最大インスタンス数')
param maxInstances int = 10

// ────────────────────────────────────────────────────────────────────────────
// 既存 Backend VMSS を参照
// ────────────────────────────────────────────────────────────────────────────
resource backendVmss 'Microsoft.Compute/virtualMachineScaleSets@2023-09-01' existing = {
  name: backendVmssName
}

// ────────────────────────────────────────────────────────────────────────────
// 予測オートスケール設定
//
// NOTE:
//   - 予測オートスケールは標準オートスケール（CPU > 70% / 5 分）と共存させる
//   - ForecastOnly: スケール操作は行わず予測需要グラフだけを生成する（学習フェーズ）
//   - Enabled: 実際にスケール操作を行う（学習 7 日以上経過後に切り替え）
//   - 標準オートスケールは deploy-phase3-aiops.ps1 Phase 5 で別途設定済み
//     このリソースは predictiveAutoscalePolicy のみ追加/上書きする
// ────────────────────────────────────────────────────────────────────────────
resource predictiveAutoscale 'Microsoft.Insights/autoscalesettings@2022-10-01' = {
  name: 'autoscale-backend-${env}'
  location: location
  properties: {
    targetResourceUri: backendVmss.id
    enabled: true
    profiles: [
      {
        name: 'DefaultProfile'
        capacity: {
          minimum: string(minInstances)
          maximum: string(maxInstances)
          default: string(minInstances)
        }
        rules: [
          // スケールアウト: CPU 平均 > 70% が 5 分継続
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
          // スケールイン: CPU 平均 < 30% が 10 分継続
          {
            metricTrigger: {
              metricName: 'Percentage CPU'
              metricResourceUri: backendVmss.id
              timeGrain: 'PT1M'
              statistic: 'Average'
              timeWindow: 'PT10M'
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
      scaleMode: scaleMode
      // scaleLookAheadTime: 予測先読み時間（省略時は Azure が自動決定、通常 5〜20 分）
    }
  }
}
