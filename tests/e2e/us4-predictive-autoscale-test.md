# US4 予測オートスケール E2E テスト手順書

**シナリオ**: `demo-warmup-load.sh` による 7 日間の学習データ蓄積 → 予測オートスケールが需要予測に基づき事前スケールアウト → 実際のスパイク到来前にインスタンス数が増加していることを確認  
**合否基準**: スパイク到来 **前** にスケーリング履歴に「予測に基づくスケールアウト」イベントが記録されていること  
**前提条件**:
- `predictive-autoscale.bicep` を `scaleMode=ForecastOnly` でデプロイしてから **7 日以上**経過していること
- `demo-warmup-load.sh` が cron などで継続実行されており、Application Insights にトラフィックパターンが蓄積されていること
- 本テストはデモ当日に実施（学習期間終了後に `scaleMode=Enabled` に切り替えて実施）

---

## 事前チェックリスト（テスト開始前）

- [ ] 予測オートスケールが `Enabled` モードで稼働していることを確認:
  ```bash
  az monitor autoscale show \
    --resource-group rg-library-vmss-prod \
    --name autoscale-vmss-backend-predictive-prod \
    --query "predictiveAutoscalePolicy.scaleMode" -o tsv
  ```
  期待値: `Enabled`
- [ ] スケーリング履歴に「予測に基づくスケールアウト」が既に記録されているか確認（学習 7 日後の場合は記録があるはず）
- [ ] Backend VMSS の現在インスタンス数を記録: ____ 台

---

## scaleMode=Enabled への切り替え（テスト当日）

7 日間の ForecastOnly 期間終了後に実行:

```powershell
az deployment group create \
  --resource-group rg-library-vmss-prod \
  --template-file infra/modules/predictive-autoscale.bicep \
  --parameters backendVmssName=vmss-backend-prod env=prod scaleMode=Enabled
```

- [ ] デプロイ完了を確認
- **記録**: Enabled に切り替えた時刻 ____:____

---

## テスト実行手順

### ステップ 1: 需要予測グラフの確認（T=0:00）

確認場所: Azure Portal → `vmss-backend-prod` → **スケーリング** → **予測オートスケール**

- [ ] **予測需要グラフ**（点線）が表示されていること
- [ ] 予測需要グラフと実績グラフ（実線）が表示されていること
- **スクリーンショット**: `ss-us4-step1-forecast-graph.png` として保存 📸（グラフ全体。点線の予測需要と実線の実績の両方が見えること）

---

### ステップ 2: スパイク負荷の注入（T=0:00）

```bash
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=10
export RPS=200
bash scripts/demo-spike-load.sh
```

- [ ] 負荷注入が開始されていること
- **記録**: 実行開始時刻 ____:____

---

### ステップ 3: 予測に基づくスケールアウトの確認（T=-5:00〜+5:00）

確認場所: Azure Portal → `vmss-backend-prod` → **スケーリング** → **スケーリング履歴**

- [ ] スケーリング履歴に **「Predictive scale out」** または **「予測スケールアウト」** イベントが記録されていること
- [ ] スケールアウトのタイムスタンプが **スパイク到来前**（または同時刻）であること
- **記録**: スケールアウトイベントのタイムスタンプ ____:____（スパイク注入より ____ 分前）
- **スクリーンショット**: `ss-us4-step3-scale-history.png` として保存 📸（スケーリング履歴。予測スケールアウトのイベントが見えること）

---

### ステップ 4: 事前スケールアウトにより CPU が安定していることを確認（T=0:05〜10:00）

確認場所: Azure Portal → `vmss-backend-prod` → **メトリクス** → `Percentage CPU`

- [ ] US8 シナリオ（事前スケールアウトなし）と比べて CPU ピークが低いこと
  - US8 での CPU ピーク: ____% → 本テストでの CPU ピーク: ____%
- **スクリーンショット**: `ss-us4-step4-cpu-comparison.png` として保存 📸

---

## 合否判定

| 項目 | 合否基準 | 実測値 | 判定 |
|------|---------|-------|------|
| 予測需要グラフの表示 | グラフ上で点線が確認できること | ☐ あり ☐ なし | ☐ 合 ☐ 否 |
| 予測スケールアウトイベントの記録 | スケーリング履歴に記録されること | ☐ あり ☐ なし | ☐ 合 ☐ 否 |
| スパイク前のスケールアウト | 到来前または同時刻 | ____ 分前 | ☐ 合 ☐ 否 |
| **総合** | **全項目合格** | — | ☐ **PASS** ☐ **FAIL** |

> **注意**: 学習データが不足している場合（7 日未満）、予測需要グラフが表示されないことがある。  
> その場合は `ForecastOnly` モードで確認した結果を記録し、**判定を保留**とする。

---

## テスト後の後片付け

デモ終了後は必要に応じて scaleMode を ForecastOnly に戻す:

```powershell
az deployment group create \
  --resource-group rg-library-vmss-prod \
  --template-file infra/modules/predictive-autoscale.bicep \
  --parameters backendVmssName=vmss-backend-prod env=prod scaleMode=ForecastOnly
```

---

## テスト結果記録

| 項目 | 値 |
|------|-----|
| 実施日 | |
| 実施者 | |
| 学習データ蓄積日数 | |
| 判定 | |
| 特記事項 | |
