// ⚠️ ─────────────────────────────────────────────────────────────────────── ⚠️
// PLACEHOLDER FILE — このファイルは現時点でデプロイ不可です
//
// 理由: 2026-06-11 時点で "Microsoft.SREAgent" は Azure に登録されていない名前空間です。
//       Azure SRE Agent は Azure Portal からのみ作成できます（ARM/Bicep デプロイ非対応）。
//
// 対応: aiops-deploy-guide.md の Phase 2 (3.3.3) に従ってポータルから手動作成してください。
//       このファイルは Microsoft.SREAgent の ARM API が GA した際に実際のリソース定義を
//       記述するためのプレースホルダーとして残しています。
// ⚠️ ─────────────────────────────────────────────────────────────────────── ⚠️

@description('デプロイリージョン（SRE Agent は Japan East 非対応のため eastus 等を指定）')
param location string

@description('環境識別子（prod 等）')
param env string

@description('監視対象リソースグループ名')
param targetResourceGroupName string

@description('law-library-vmss-prod の Azure リソース ID')
param logAnalyticsWorkspaceId string

@description('appi-library-vmss-prod の Azure リソース ID')
param appInsightsId string

// ────────────────────────────────────────────────────────────────────────────
// SRE Agent
// NOTE: リソース種別とAPIバージョンは SRE Agent GA 公開時の公式ドキュメントに合わせて
//       更新してください。以下は 2026-06-11 時点のプレースホルダーです。
// ────────────────────────────────────────────────────────────────────────────
resource sreAgent 'Microsoft.SREAgent/agents@2025-12-01' = {
  name: 'sre-agent-library-vmss-${env}'
  location: location
  identity: {
    type: 'SystemAssigned'
  }
  properties: {
    targetScope: {
      resourceGroupId: resourceId('Microsoft.Resources/resourceGroups', targetResourceGroupName)
    }
    dataConnectors: [
      {
        type: 'LogAnalyticsWorkspace'
        resourceId: logAnalyticsWorkspaceId
      }
      {
        type: 'ApplicationInsights'
        resourceId: appInsightsId
      }
    ]
    displayName: 'Library System SRE Agent (${env})'
    description: '図書館書籍検索システム (rg-library-vmss-prod) の自律監視・インシデント対応'
  }
}

// ────────────────────────────────────────────────────────────────────────────
// 出力
// ────────────────────────────────────────────────────────────────────────────
@description('SRE Agent マネージドアイデンティティのプリンシパル ID（RBAC 割り当てに使用）')
output sreAgentManagedIdentityPrincipalId string = sreAgent.identity.principalId

@description('SRE Agent のリソース ID')
output sreAgentResourceId string = sreAgent.id
