# US3 DB フェイルオーバー自動検知 E2E テスト手順書

**シナリオ**: Chaos Studio で DB プライマリ VM を停止 → pg_auto_failover がスタンバイに切り替え → SRE Agent がフェイルオーバーを検知してインシデント起票 → 書籍検索 API の継続稼働を確認  
**合否基準**: SRE Agent がフェイルオーバーを **5 分以内**に検知してインシデント起票し、API が継続稼働していること  
**前提条件**:
- Phase 1〜4 のデプロイが完了していること
- `vm-db-primary-prod` と `vm-db-standby-prod` の pg_auto_failover が正常動作していること
- Chaos Studio の `exp-db-primary-stop` 実験が登録済みであること

---

## 事前チェックリスト（テスト開始前）

- [ ] pg_auto_failover の状態を確認（プライマリが `primary` ロール）:
  ```bash
  # vm-db-standby-prod に SSH して確認
  pg_autoctl show state
  ```
  期待出力: `vm-db-primary-prod` が `primary`、`vm-db-standby-prod` が `secondary`
- [ ] 書籍検索 API が正常動作していること:
  ```bash
  curl -s "https://<AGW-IP>/api/books" | head -100
  ```
- [ ] SRE Agent ダッシュボード → **Incidents** タブを開いておく

---

## テスト実行手順

### ステップ 1: DB プライマリ VM の停止（T=0:00）

```powershell
# ドライランで確認
.\scripts\demo-inject-fault.ps1 -Scenario us3-db-stop -DryRun
# 本番実行（5 分間 DB プライマリを停止）
.\scripts\demo-inject-fault.ps1 -Scenario us3-db-stop
```

- [ ] Chaos Studio 実験 `exp-db-primary-stop` が Started 状態になっていること
- **記録**: 実行開始時刻 ____:____

---

### ステップ 2: pg_auto_failover によるフェイルオーバー確認（T=0:00〜2:00）

```bash
# vm-db-standby-prod でフェイルオーバー状態を確認
pg_autoctl show state
```

- [ ] `vm-db-standby-prod` が `primary` ロールに昇格していること
- **記録**: フェイルオーバー完了時刻 ____:____
- **スクリーンショット**: `ss-us3-step2-failover.png` として保存 📸

---

### ステップ 3: 書籍検索 API の継続稼働確認（T=0:01〜3:00）

```bash
# フェイルオーバー中もリクエストが成功することを確認
for i in {1..10}; do
  curl -s -o /dev/null -w "%{http_code}\n" "https://<AGW-IP>/api/books"
  sleep 3
done
```

- [ ] 全リクエストで HTTP 200 が返っていること（一時的な 5xx は最大 30 秒以内であること）
- **スクリーンショット**: `ss-us3-step3-api-continuity.png` として保存 📸

---

### ステップ 4: SRE Agent インシデント起票確認（T=0:00〜5:00）

確認場所: SRE Agent ダッシュボード → **Incidents**

- [ ] DB フェイルオーバーに関連するインシデントが起票されていること（**5 分以内**）
- [ ] RCA に "database failover" または "vm-db-primary-prod unavailable" が含まれること
- **記録**: インシデント起票時刻 ____:____（DB 停止から ____ 分 ____ 秒）
- **スクリーンショット**: `ss-us3-step4-incident.png` として保存 📸

---

## 合否判定

| 項目 | 合否基準 | 実測値 | 判定 |
|------|---------|-------|------|
| pg_auto_failover 切り替え | 2 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| API 継続稼働（5xx 許容） | 30 秒以内に回復 | ____ 秒 | ☐ 合 ☐ 否 |
| SRE Agent インシデント起票 | 5 分以内 | ____ 分 | ☐ 合 ☐ 否 |
| **総合** | **全項目合格** | — | ☐ **PASS** ☐ **FAIL** |

---

## テスト後の後片付け

Chaos Studio 実験は 5 分で自動終了します。DB プライマリが復旧後、pg_auto_failover により元の `primary` ロールに戻るか確認してください:

```bash
# vm-db-primary-prod が復旧後に secondary になっていることを確認
pg_autoctl show state
```

---

## テスト結果記録

| 項目 | 値 |
|------|-----|
| 実施日 | |
| 実施者 | |
| 判定 | |
| 特記事項 | |
