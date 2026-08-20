using 'main.bicep'

// ─── このファイルは dev 環境用（Git 管理対象）────────────────────────────
// シークレットはファイルに直書きせず、環境変数として設定してから実行してください。
//
// PowerShell の場合:
//   $env:JWT_SIGNING_KEY   = '<256bit以上のランダム文字列>'
//   $env:DB_ADMIN_PASSWORD = '<DBパスワード>'
//
// bash の場合:
//   export JWT_SIGNING_KEY='<256bit以上のランダム文字列>'
//   export DB_ADMIN_PASSWORD='<DBパスワード>'

param location = 'japaneast'
param env = 'prod'
param alertEmail = readEnvironmentVariable('ALERT_EMAIL', 'alerts@example.com')

// シークレットは環境変数から読み込む（平文で書かない）
// 第2引数はデフォルト値。CLI の --parameters で上書き可能。
param jwtSigningKey      = readEnvironmentVariable('JWT_SIGNING_KEY', '')
param dbAdminPassword    = readEnvironmentVariable('DB_ADMIN_PASSWORD', '')
param vmssAdminPassword  = readEnvironmentVariable('VMSS_ADMIN_PASSWORD', '')
