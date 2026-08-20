# US6 動的しきい値アラート E2E テスト手順書

**シナリオ**: Chaos Studio でネットワーク遅延を注入 → 動的しきい値アラートのみ発報 → 静的しきい値アラートは発報しない → SRE Agent が動的アラートを検知してインシデント起票  
**合否基準**: 動的アラートが発報し、静的アラートが発報しない差異をデモで示せること  
**前提条件**:
- Phase 1〜4 のデプロイが完了していること（`enableAgentBasedFaults=true`）
- `aiops-alert-rules.bicep` がデプロイ済みで 4 本のアラートルールが有効であること
- Application Insights が Backend VMSS からリクエストを受信していること（ベースライン蓄積済み）

---

## 事前チェックリスト（テスト開始前）

- [ ] Azure Monitor → **アラート** で 4 本のアラートルールが「有効」であることを確認
  - [ ] `alert-api-response-dynamic-prod` — 有効
  - [ ] `alert-api-response-static-prod` — 有効
  - [ ] `alert-cpu-dynamic-prod` — 有効
  - [ ] `alert-cpu-static-prod` — 有効
- [ ] Azure Monitor → **アラート** の現在の Fired 件数を記録: ____ 件
- [ ] Application Insights → **パフォーマンス** で直近 1 時間の平均レスポンスタイムを確認: ____ ms
- [ ] `alert-api-response-dynamic-prod` の動的しきい値グラフ（青い許容帯域）を確認
  - **スクリーンショット**: `ss-us6-baseline-dynamic-threshold.png` として保存 📸（注入前のベースライン）

---

## テスト実行手順

### ステップ 1: ネットワーク遅延の注入（T=0:00）

```powershell
# ドライランで確認
.\scripts\demo-inject-fault.ps1 -Scenario us6-network-delay -DryRun
# 本番実行（10 分間 2000ms の遅延を注入）
.\scripts\demo-inject-fault.ps1 -Scenario us6-network-delay
```

- [ ] Chaos Studio 実験 `exp-api-network-delay` が Started 状態になっていること
- **記録**: 実行開始時刻 ____:____

---

### ステップ 2: Application Insights でのレスポンスタイム上昇確認（T=0:01〜3:00）

確認場所: Application Insights → **調査** → **パフォーマンス**

- [ ] API レスポンスタイムが上昇していること
- **記録**: 注入後のレスポンスタイム: ____ ms
- **スクリーンショット**: `ss-us6-step2-latency.png` として保存 📸

---

### ステップ 3: 動的しきい値アラートの発報確認（T=0:02〜7:00）

確認場所: Azure Monitor → **アラート** → `alert-api-response-dynamic-prod`

- [ ] `alert-api-response-dynamic-prod` が **Fired** 状態になっていること ✅
- **記録**: 動的アラート発報時刻 ____:____

確認場所: `alert-api-response-dynamic-prod` → **アラートルール** → **メトリクスグラフ**

- [ ] 青い許容帯域（動的しきい値）からレスポンスタイムが逸脱していること
- **スクリーンショット**: `ss-us6-step3-dynamic-fired.png` として保存 📸（動的しきい値グラフ、帯域逸脱が見えること）

---

### ステップ 4: 静的しきい値アラートが発報しないことの確認（T=0:02〜7:00）

確認場所: Azure Monitor → **アラート** → `alert-api-response-static-prod`

- [ ] `alert-api-response-static-prod` が **Resolved / OK** 状態のままであること ✅（発報しないこと）
- **記録**: 静的アラートの状態: ____
- **スクリーンショット**: `ss-us6-step4-static-ok.png` として保存 📸（静的アラートが OK のまま）

> **デモポイント**: 2000ms の遅延は平常時の数倍だが、絶対値としては静的しきい値（3000ms）を超えていない場合に動的しきい値だけが発報するという差を示す。

---

### ステップ 5: SRE Agent によるアラート検知とインシデント対応確認（T=0:05〜10:00）

確認場所: SRE Agent ダッシュボード → **Incidents**

- [ ] 動的アラートを起点としたインシデントが起票されていること
- [ ] "Network latency" または "response time" に関連する RCA が含まれること
- **スクリーンショット**: `ss-us6-step5-incident.png` として保存 📸

---

## 合否判定

| 項目 | 合否基準 | 実測値 | 判定 |
|------|---------|-------|------|
| 動的アラートの発報 | Fired になること | ☐ あり ☐ なし | ☐ 合 ☐ 否 |
| 静的アラートが発報しない | OK / Resolved のまま | ☐ 発報なし ☐ 発報あり | ☐ 合 ☐ 否 |
| 動的しきい値グラフの帯域逸脱 | グラフ上で確認できること | ☐ 確認 ☐ 未確認 | ☐ 合 ☐ 否 |
| SRE Agent インシデント起票 | 10 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| **総合** | **全項目合格** | — | ☐ **PASS** ☐ **FAIL** |

---

## テスト後の後片付け

Chaos Studio 実験は 10 分で自動終了します。手動で停止する場合:

```bash
az rest --method POST \
  --url "https://management.azure.com/subscriptions/<サブスクリプションID>/resourceGroups/rg-library-vmss-prod/providers/Microsoft.Chaos/experiments/exp-api-network-delay/cancel?api-version=2023-11-01"
```

---

## テスト結果記録

| 項目 | 値 |
|------|-----|
| 実施日 | |
| 実施者 | |
| 判定 | |
| 特記事項 | |
