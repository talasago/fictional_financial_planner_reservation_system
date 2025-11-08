# 技術スタック

## アーキテクチャ

**アプリケーションタイプ**: API専用Railsアプリケーション
**設計パターン**: JSONレスポンスを返すRESTful API
**モジュール名**: `Workspace` (`config/application.rb`で定義)

このアプリケーションはRails 8.0.3のAPI専用規約に従い、API操作に最適化されたミドルウェア構成（デフォルトではセッション、フラッシュ、クッキーなし）を採用しています。ただし、簡易認証のためにセッション機能は有効化されています。

## バックエンド

### コアフレームワーク
- **Ruby**: 3.4.6
- **Rails**: 8.0.3（APIモード）
- **Webサーバー**: Puma (>= 5.0)

### データベース
- **プライマリデータベース**: MySQL 8以降
- **データベースアダプタ**: mysql2 (~> 0.5)
- **スキーマ管理**: Ridgepole (`db/Schemafile`での宣言的スキーマ定義)

### Railsインフラストラクチャ
- **キャッシュ**: Solid Cache (データベースバックドキャッシング)
- **バックグラウンドジョブ**: Solid Queue (データベースバックドActive Jobアダプタ)
- **WebSocket**: Solid Cable (データベースバックドAction Cableアダプタ)

### デプロイとパフォーマンス
- **コンテナ化**: Dockerfileによるサポート
- **オーケストレーション**: Kamal (アプリケーションデプロイ)
- **パフォーマンス**: Thruster (HTTPアセットキャッシング/圧縮とX-Sendfileアクセラレーション)
- **起動最適化**: Bootsnap

## 開発環境

### 必須ツール
- Ruby 3.4.6 (バージョン管理には`.ruby-version`を使用)
- MySQL 5.6.4+
- Bundler (Ruby依存関係管理)
- Docker (オプション、コンテナ化デプロイ用)

### オプション依存関係
- Git (バージョン管理)
- Rubyバージョンマネージャー (rbenv、rvm、またはasdf)

## よく使うコマンド

### セットアップ
```bash
bundle install                    # 依存関係のインストール
bin/rails db:create              # データベース作成
bin/rails db:ridgepole:apply     # データベーススキーマの適用
bin/rails db:seed                # シードデータの読み込み
```

### 開発
```bash
bin/rails server                 # 開発サーバー起動 (ポート3000)
bin/rails test                   # テストスイート実行
bin/rails console                # Railsコンソールを開く
```

### コード品質
```bash
bin/rubocop                      # コードスタイルチェック (RuboCop Rails Omakase)
bin/brakeman                     # セキュリティ脆弱性スキャン
```

### データベース
```bash
bin/rails db:ridgepole:apply     # スキーマ変更の適用
bin/rails db:ridgepole:apply --dry-run  # 変更のプレビュー
```

### デプロイ
```bash
kamal setup                      # 初期デプロイメントセットアップ
kamal deploy                     # アプリケーションデプロイ
```

## 環境変数

### データベース設定 (開発/テスト環境)
- `DATABASE_USERNAME`: MySQLユーザー名 (デフォルト: root)
- `DATABASE_PASSWORD`: MySQLパスワード (デフォルト: 空)
- `DATABASE_HOST`: MySQLホスト (デフォルト: 127.0.0.1)

### 本番環境設定
- `DATABASE_URL`: SSLモードを含む完全なデータベースURL (Render + Aiven使用時は必須)
  - 形式: `mysql2://user:pass@host:port/database?ssl-mode=REQUIRED`
- `RAILS_ENV`: Rails環境 (デフォルト: development)
- `RAILS_MASTER_KEY`: 認証情報暗号化用のマスターキー (本番環境のみ)

## ポート設定

- **開発サーバー**: 3000 (HTTP)
- **データベース**: 3306 (MySQLデフォルト)

## コード品質ツール

### リント
- **RuboCop**: Rails Omakase設定 (`.rubocop.yml`)
- **標準**: Railsコミュニティの規約に従う

### セキュリティ
- **Brakeman**: 静的解析セキュリティスキャナー
- **自動チェック**: CI/CDパイプラインで実行

## テスト

- **フレームワーク**: RSpec
- **テストヘルパー**: `spec/spec_helper.rb`, `spec/rails_helper.rb`
- **テスト配置**: `spec/`ディレクトリ配下のサブディレクトリ（models、controllers、requestsなど）
- **補助ツール**:
  - **FactoryBot**: テストデータの生成
  - **Faker**: ダミーデータの生成
  - **Shoulda Matchers**: モデルのバリデーションやアソシエーションテスト用マッチャー

## デプロイメントプラットフォーム

### サポート対象プラットフォーム
- **Render**: Aiven MySQLを使用したWebサービス
- **Docker**: Dockerfileを使用したコンテナ化デプロイ
- **Kamal**: Dockerをサポートする任意のVPSまたはクラウドプラットフォーム

### 本番環境データベース
- **Aiven MySQL**: SSL/TLS暗号化を使用したマネージドMySQL
- **接続**: セキュリティのためSSL必須
- **証明書**: 信頼されたCA証明書を使用（カスタムCA不要）
