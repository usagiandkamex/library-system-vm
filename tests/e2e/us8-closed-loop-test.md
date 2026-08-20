# US8 クローズドループ E2E テスト手順書

**シナリオ**: 高負荷注入 → Azure Monitor アラート発報 → SRE Agent インシデント起票 → VMSS スケールアウト → CPU 正常化 → SRE Agent ミティゲート  
**合否基準**: 全ステップが **10 分以内**に完了すること  
**実施者**: デモ担当者  
**前提条件**:
- Phase 1〜3 のデプロイが完了していること
- Backend VMSS に標準オートスケール設定（CPU > 70% / 5 分 / +1）が適用済みであること
- SRE Agent が `rg-library-vmss-prod` のリソースを認識していること

---

## 事前チェックリスト（テスト開始前）

- [ ] Azure CLI にログイン済み（`az account show` で確認）
- [ ] Backend VMSS の現在インスタンス数を記録: ____ 台
- [ ] Azure Portal → `vmss-backend-prod` → スケーリング → 標準ルールが「有効」になっていること
- [ ] SRE Agent ダッシュボード → **Incidents** タブを開いておく
- [ ] Azure Monitor → **アラート** ページを別タブで開いておく
- [ ] `TARGET_URL` に AGW パブリック IP を設定済み

```bash
# 事前確認コマンド
az vmss show --resource-group rg-library-vmss-prod --name vmss-backend-prod \
  --query "sku.capacity" -o tsv
```

---

## テスト実行手順

### ステップ 1: 高負荷注入（T=0:00）

```bash
export TARGET_URL="https://<AGW-パブリックIP>/api"
export DURATION_MIN=15
export RPS=200
bash scripts/demo-spike-load.sh
```

- [ ] スクリプトが正常に起動し、リクエスト送信ログが流れていること
- **記録**: 実行開始時刻 ____:____

---

### ステップ 2: CPU 上昇確認（T=0:00〜2:00）

確認場所: Azure Portal → `vmss-backend-prod` → **メトリクス** → `Percentage CPU`

- [ ] CPU 使用率が **70% を超えた**こと
- **記録**: 70% 超過時刻 ____:____
- **スクリーンショット**: `ss-step2-cpu-spike.png` として保存 📸

---

### ステップ 3: Azure Monitor アラート発報確認（T=0:02〜5:00）

確認場所: Azure Monitor → **アラート** → `alert-cpu-dynamic-prod`

- [ ] `alert-cpu-dynamic-prod` が **Fired** 状態になっていること
- [ ] アラートの「発報時刻」を確認: ____:____
- **記録**: 高負荷注入から発報まで ____ 分 ____ 秒 (**合否基準: 5 分以内**)
- **スクリーンショット**: `ss-step3-alert-fired.png` として保存 📸

---

### ステップ 4: SRE Agent インシデント起票確認（T=0:03〜5:00）

確認場所: SRE Agent ダッシュボード → **Incidents**

- [ ] 新規インシデントが自動起票されていること
- [ ] インシデントタイトルに "CPU" または "utilization" が含まれること
- [ ] **RCA サマリー**が表示されていること（高負荷による CPU 上昇の原因分析）
- [ ] **推奨アクション**（スケールアウトの承認）が提示されていること
- **記録**: インシデント起票時刻 ____:____
- **スクリーンショット**: `ss-step4-incident-created.png` として保存 📸（インシデント詳細画面）

---

### ステップ 5: VMSS スケールアウト確認（T=0:05〜7:00）

確認場所: Azure Portal → `vmss-backend-prod` → **インスタンス**

- [ ] インスタンス数が増加していること（例: 2 → 3 台）
- **記録**: スケールアウト後のインスタンス数 ____ 台 / 確認時刻 ____:____
- **記録**: 高負荷注入からスケールアウトまで ____ 分 ____ 秒
- **スクリーンショット**: `ss-step5-scale-out.png` として保存 📸

---

### ステップ 6: CPU 正常化確認（T=0:07〜9:00）

確認場所: Azure Portal → `vmss-backend-prod` → **メトリクス** → `Percentage CPU`

- [ ] CPU 使用率が **正常範囲（< 50%）に戻った**こと
- **記録**: CPU 正常化時刻 ____:____
- **スクリーンショット**: `ss-step6-cpu-normalized.png` として保存 📸

---

### ステップ 7: SRE Agent インシデント解消確認（T=0:09〜10:00）

確認場所: SRE Agent ダッシュボード → **Incidents** → 該当インシデント詳細

- [ ] インシデントが **Mitigated** または **Resolved** に遷移していること
- [ ] インシデントタイムラインに以下のすべてが記録されていること:
  - [ ] `Alert Detected`: CPU 動的しきい値超過検知
  - [ ] `Incident Created`: RCA と推奨アクション
  - [ ] `Scale-out Triggered`: VMSS インスタンス追加
  - [ ] `Recovery Detected`: CPU 正常化を検知
  - [ ] `Incident Mitigated`: スケーリングによる自動対応完了
- **記録**: インシデント解消時刻 ____:____
- **スクリーンショット**: `ss-step7-incident-resolved.png` として保存 📸（タイムライン全体）

---

## 合否判定

| 項目 | 合否基準 | 実測値 | 判定 |
|------|---------|-------|------|
| アラート発報までの時間 | 5 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| SRE Agent インシデント起票 | 5 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| VMSS スケールアウト発動 | 7 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| CPU 正常化 | 9 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| インシデント解消（Mitigated） | 10 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| **総合** | **全項目合格** | — | ☐ **PASS** ☐ **FAIL** |

---

## フォールバック手順

**高負荷で CPU が上がらない場合**:

```powershell
# Chaos Studio の CPU pressure を代替手段として使用
.\scripts\demo-inject-fault.ps1 -Scenario us2-cpu-pressure
```

**VMSS スケールアウトが遅い場合**:

Azure Portal → オートスケール設定 → 詳細設定 → クールダウン: 60 秒 に短縮する

---

## テスト後の後片付け

```bash
# demo-spike-load.sh が終了しているか確認（Ctrl+C で強制停止）

# VMSS インスタンス数を元に戻す（スケールインを待つか手動で縮小）
az vmss scale --resource-group rg-library-vmss-prod \
  --name vmss-backend-prod --new-capacity 2
```

---

## テスト結果記録

| 項目 | 値 |
|------|-----|
| 実施日 | |
| 実施者 | |
| 総所要時間 | |
| 判定 | |
| 特記事項 | |
