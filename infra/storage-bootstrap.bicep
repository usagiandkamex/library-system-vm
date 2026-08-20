// ── ストレージブートストラップ ────────────────────────────────────────────
// 事前にアーティファクト用ストレージアカウントだけを作成するテンプレート。
// 用途: main.bicep (VMSS を含む) をデプロイする前にストレージを作成し、
//       アーティファクトをアップロードしておくことで、VMSS 初回起動時に
//       cloud-init がリトライなしで即座にアーティファクトを取得できる。
//
// デプロイコマンド例:
//   az deployment sub create \
//     --location japaneast \
//     --template-file storage-bootstrap.bicep \
//     --parameters env=prod
targetScope = 'subscription'

@description('デプロイ対象のリージョン')
param location string = 'japaneast'

@description('環境識別子（dev, prod 等）')
param env string = 'dev'

resource rg 'Microsoft.Resources/resourceGroups@2023-07-01' = {
  name: 'rg-library-vmss-${env}'
  location: location
}

module storage 'modules/storage.bicep' = {
  name: 'storage'
  scope: rg
  params: {
    location: location
    env: env
  }
}

output storageAccountName string = storage.outputs.storageAccountName
