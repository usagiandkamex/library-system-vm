# US2 パフォーマンス劣化自動診断 E2E テスト手順書

**シナリオ**: Chaos Studio で CPU 高負荷を注入 → API レスポンスタイム上昇 → SRE Agent が劣化箇所を特定・診断 → 推奨対応策提示  
**合否基準**: SRE Agent が **10 分以内**に劣化箇所の特定と推奨対応策を提示すること  
**前提条件**:
- Phase 1〜4 のデプロイが完了していること（`enableAgentBasedFaults=true`）
- Chaos Studio Agent が VMSS インスタンスにインストール済みであること
- Application Insights が Backend VMSS からメトリクスを受信していること

---

## 事前チェックリスト（テスト開始前）

- [ ] SRE Agent ダッシュボード → **Incidents** タブを開いておく（既存インシデント件数: ____ 件）
- [ ] Application Insights → **調査** → **パフォーマンス** で現在のレスポンスタイムを確認: ____ ms
- [ ] `demo-inject-fault.ps1` が最新バージョンであること

---

## テスト実行手順

### ステップ 1: CPU 高負荷の注入（T=0:00）

```powershell
# ドライランで確認
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure -DryRun
# 本番実行（10 分間 CPU 95% を維持）
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure
```

- [ ] Chaos Studio 実験 `exp-backend-cpu-pressure` が Started 状態になっていること
- **記録**: 実行開始時刻 ____:____

---

### ステップ 2: Application Insights でのレスポンスタイム上昇確認（T=0:01〜3:00）

確認場所: Application Insights → **調査** → **パフォーマンス** → `GET /api/books`

- [ ] レスポンスタイムが平常時より **2 倍以上**に上昇していること
- **記録**: 上昇後のレスポンスタイム: ____ ms（平常時 ____ ms）
- **スクリーンショット**: `ss-us2-step2-response-time.png` として保存 📸

---

### ステップ 3: SRE Agent による劣化箇所の特定確認（T=0:02〜5:00）

確認場所: SRE Agent ダッシュボード → **Incidents** または **Diagnostics**

- [ ] 新規インシデントまたは診断イベントが表示されていること
- [ ] 劣化箇所として "Backend VMSS" または "CPU pressure" が特定されていること
- [ ] 診断結果に具体的な影響サービス・インスタンスが列挙されていること
- **記録**: 診断完了時刻 ____:____
- **スクリーンショット**: `ss-us2-step3-diagnosis.png` として保存 📸（診断詳細画面）

---

### ステップ 4: 推奨対応策の提示確認（T=0:05〜10:00）

確認場所: SRE Agent ダッシュボード → インシデント詳細 → **Recommended Actions**

- [ ] 推奨対応策が 1 件以上提示されていること
  - 例: "Scale out VMSS", "Investigate CPU-intensive processes", "Review autoscale policy"
- [ ] 推奨アクションに根拠（影響メトリクス・ログへのリンク）が含まれていること
- **スクリーンショット**: `ss-us2-step4-recommendations.png` として保存 📸

---

## 合否判定

| 項目 | 合否基準 | 実測値 | 判定 |
|------|---------|-------|------|
| API レスポンスタイム上昇 | 平常時の 2 倍以上 | ____ ms | ☐ 合 ☐ 否 |
| 劣化箇所の特定 | 10 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| 推奨対応策の提示 | 10 分以内に 1 件以上 | ☐ あり ☐ なし | ☐ 合 ☐ 否 |
| **総合** | **全項目合格** | — | ☐ **PASS** ☐ **FAIL** |

---

## テスト後の後片付け

Chaos Studio 実験は 10 分で自動終了します。手動で停止する場合:

```bash
az rest --method POST \
  --url "https://management.azure.com/subscriptions/<サブスクリプションID>/resourceGroups/rg-library-vmss-prod/providers/Microsoft.Chaos/experiments/exp-backend-cpu-pressure/cancel?api-version=2023-11-01"
```

---

## テスト結果記録

| 項目 | 値 |
|------|-----|
| 実施日 | |
| 実施者 | |
| 判定 | |
| 特記事項 | |
