@description('デプロイ先リージョン')
param location string

@description('環境識別子')
param env string

@description('DB VM を配置するサブネット ID')
param dbSubnetId string

@description('DB 管理ユーザーパスワード')
@secure()
param dbAdminPassword string

// ── DB プライマリ NIC ──────────────────────────────
resource primaryNic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-db-primary-${env}'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: { id: dbSubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

// ── DB レプリカ NIC ────────────────────────────────
resource replicaNic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-db-replica-${env}'
  location: location
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: { id: dbSubnetId }
          privateIPAllocationMethod: 'Dynamic'
        }
      }
    ]
  }
}

// ── DB プライマリ VM ───────────────────────────────
resource dbPrimary 'Microsoft.Compute/virtualMachines@2023-09-01' = {
  name: 'vm-db-primary-${env}'
  location: location
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v3' }
    storageProfile: {
      osDisk: {
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Standard_LRS' }
        diskSizeGB: 64
      }
      dataDisks: [
        {
          lun: 0
          createOption: 'Empty'
          diskSizeGB: 128
          managedDisk: { storageAccountType: 'Standard_LRS' }
        }
      ]
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
    }
    osProfile: {
      computerName: 'db-primary'
      adminUsername: 'dbadmin'
      adminPassword: dbAdminPassword
      linuxConfiguration: {
        disablePasswordAuthentication: false
      }
      customData: base64(replace('''
#cloud-config
# DB プライマリ VM 初期設定: PostgreSQL 16 インストール + librarydb/libraryuser 作成
# DB_USER_PASSWORD は Bicep 内で置換される
runcmd:
  # Azure VM 起動直後の unattended-upgrades による dpkg ロック競合を回避（最大60秒待機）
  - DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=60 -y curl ca-certificates lsb-release
  - install -d /usr/share/postgresql-common/pgdg
  - curl -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc --fail https://www.postgresql.org/media/keys/ACCC4CF8.asc
  - sh -c 'echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list'
  - apt-get update
  - DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=300 -y postgresql-16
  - systemctl enable postgresql@16-main
  - systemctl start postgresql@16-main
  # PostgreSQL 起動完了待ち（最大 60 秒）
  - |
    for i in $(seq 1 12); do
      if sudo -u postgres psql -c "SELECT 1" >/dev/null 2>&1; then
        echo "[cloud-init] PostgreSQL ready"
        break
      fi
      echo "[cloud-init] Waiting for PostgreSQL... attempt $i"
      sleep 5
    done
  # データベース・ユーザー作成
  - sudo -u postgres psql -c "SELECT 1 FROM pg_database WHERE datname='librarydb'" | grep -q 1 || sudo -u postgres psql -c "CREATE DATABASE librarydb;"
  - sudo -u postgres psql -c "SELECT 1 FROM pg_roles WHERE rolname='libraryuser'" | grep -q 1 || sudo -u postgres psql -c "CREATE USER libraryuser WITH PASSWORD 'DB_USER_PASSWORD';"
  - sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE librarydb TO libraryuser;"
  # PostgreSQL 15+ は public スキーマの CREATE 権限がデフォルト剥奪 → Flyway V001 に必要
  - sudo -u postgres psql -d librarydb -c "GRANT ALL ON SCHEMA public TO libraryuser;"
  - sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON TABLES TO libraryuser;"
  - sudo -u postgres psql -d librarydb -c "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT ALL ON SEQUENCES TO libraryuser;"
  # リモート接続許可: listen_addresses を全インターフェースに変更し、バックエンドサブネットを pg_hba.conf に追加
  - sed -i "s/^#*listen_addresses.*/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf
  - echo "host all all 10.1.1.0/24 scram-sha-256" >> /etc/postgresql/16/main/pg_hba.conf
  - systemctl restart postgresql@16-main
  - echo "[cloud-init] DB primary setup complete"
''', 'DB_USER_PASSWORD', dbAdminPassword))
    }
    networkProfile: {
      networkInterfaces: [{ id: primaryNic.id }]
    }
    diagnosticsProfile: {
      bootDiagnostics: { enabled: true }
    }
  }
}

// ── DB レプリカ VM ────────────────────────────────
resource dbReplica 'Microsoft.Compute/virtualMachines@2023-09-01' = {
  name: 'vm-db-replica-${env}'
  location: location
  properties: {
    hardwareProfile: { vmSize: 'Standard_D2s_v3' }
    storageProfile: {
      osDisk: {
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Standard_LRS' }
        diskSizeGB: 64
      }
      dataDisks: [
        {
          lun: 0
          createOption: 'Empty'
          diskSizeGB: 128
          managedDisk: { storageAccountType: 'Standard_LRS' }
        }
      ]
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
    }
    osProfile: {
      computerName: 'db-replica'
      adminUsername: 'dbadmin'
      adminPassword: dbAdminPassword
      linuxConfiguration: {
        disablePasswordAuthentication: false
      }
      customData: base64('''
#cloud-config
runcmd:
  # Azure VM 起動直後の unattended-upgrades による dpkg ロック競合を回避（最大60秒待機）
  - DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=60 -y curl ca-certificates lsb-release
  - install -d /usr/share/postgresql-common/pgdg
  - curl -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc --fail https://www.postgresql.org/media/keys/ACCC4CF8.asc
  - sh -c 'echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt $(lsb_release -cs)-pgdg main" > /etc/apt/sources.list.d/pgdg.list'
  - apt-get update
  - DEBIAN_FRONTEND=noninteractive apt-get install -o DPkg::Lock::Timeout=300 -y postgresql-16
  - systemctl enable postgresql@16-main
  - systemctl start postgresql@16-main
  # リモート接続許可: フェイルオーバー昇格後にバックエンドから接続できるよう設定
  - sed -i "s/^#*listen_addresses.*/listen_addresses = '*'/" /etc/postgresql/16/main/postgresql.conf
  - echo "host all all 10.1.1.0/24 scram-sha-256" >> /etc/postgresql/16/main/pg_hba.conf
  - systemctl restart postgresql@16-main
''')
    }
    networkProfile: {
      networkInterfaces: [{ id: replicaNic.id }]
    }
    diagnosticsProfile: {
      bootDiagnostics: { enabled: true }
    }
  }
}

// ── Azure Monitor Agent 拡張（プライマリ） ──────────
resource primaryMonitorAgent 'Microsoft.Compute/virtualMachines/extensions@2023-09-01' = {
  parent: dbPrimary
  name: 'AzureMonitorLinuxAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    settings: {}
  }
}

// ── Azure Monitor Agent 拡張（レプリカ） ───────────
resource replicaMonitorAgent 'Microsoft.Compute/virtualMachines/extensions@2023-09-01' = {
  parent: dbReplica
  name: 'AzureMonitorLinuxAgent'
  location: location
  properties: {
    publisher: 'Microsoft.Azure.Monitor'
    type: 'AzureMonitorLinuxAgent'
    typeHandlerVersion: '1.0'
    autoUpgradeMinorVersion: true
    settings: {}
  }
}

// ── 出力 ─────────────────────────────────────────
output dbPrimaryPrivateIp string = primaryNic.properties.ipConfigurations[0].properties.privateIPAddress
output dbReplicaPrivateIp string = replicaNic.properties.ipConfigurations[0].properties.privateIPAddress
