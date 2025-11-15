# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## プロジェクト概要

ファイナンシャルプランナーの予約を管理するためのRails 8.0.3 API専用アプリケーションです。ユーザー/FP登録、簡易認証、予約枠管理、予約の作成・閲覧機能を提供するRESTful APIを提供します。

## 主要コマンド

**重要**: このプロジェクトでは、Gemのインストールやコマンド実行は必ずdevcontainer内で行ってください。

### devcontainer使用方法
```bash
# devcontainer内でコマンドを実行（サービス名: app）
docker compose -f .devcontainer/docker-compose.yml exec app [コマンド]

# 例: bundle install
docker compose -f .devcontainer/docker-compose.yml exec app bundle install

# 例: テスト実行
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec rspec

# 例: Railsコンソール
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails console
```

### セットアップとデータベース
```bash
docker compose -f .devcontainer/docker-compose.yml exec app bundle install                     # 依存関係のインストール
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails db:create               # データベース作成
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails db:ridgepole:apply      # スキーマ適用（Ridgepoleを使用、マイグレーションは使用しない）
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails db:seed                 # シードデータの読み込み
```

### 開発
```bash
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails server                  # 開発サーバー起動（ポート3000）
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec rspec                 # テストスイート実行
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails console                 # Railsコンソールを開く
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec rspec spec/path/to/specific_spec.rb  # 単一テストファイル実行
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec rspec spec/path/to/specific_spec.rb:line_number  # 単一テスト実行
```

### コード品質
```bash
docker compose -f .devcontainer/docker-compose.yml exec app bin/rubocop                       # コードスタイルチェック（Rails Omakase）
docker compose -f .devcontainer/docker-compose.yml exec app bin/rubocop -a                    # スタイル問題の自動修正
docker compose -f .devcontainer/docker-compose.yml exec app bin/brakeman                      # セキュリティ脆弱性スキャン
```

### 型チェック（RBS/Steep）
```bash
docker compose -f .devcontainer/docker-compose.yml exec app bin/typecheck                     # 型チェック実行
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec rbs collection list   # インストール済み型定義ライブラリの確認
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec steep check           # Steepによる型チェック（詳細）
```

### データベーススキーマ管理
```bash
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails db:ridgepole:apply --dry-run  # スキーマ変更のプレビュー
docker compose -f .devcontainer/docker-compose.yml exec app bin/rails db:ridgepole:apply            # スキーマ変更の適用
```

## アーキテクチャ

### API専用Railsアプリケーション
- **モジュール名**: `Workspace`（`config/application.rb`で定義）
- **APIパターン**: `/api`名前空間下のRESTfulリソース
- **レスポンス形式**: JSONのみ
- **認証**: シンプルなセッションベース認証（jwtベース、パスワードなし）

### Ridgepoleによるデータベーススキーマ管理
**重要**: このプロジェクトはスキーマ管理にRidgepoleを使用しており、Railsマイグレーションは使用しません。
- スキーマは`db/Schemafile`で宣言的に定義
- 変更は`bin/rails db:ridgepole:apply`で適用
- 変更は冪等性があり、バージョン管理される
- Railsマイグレーションを作成しないこと（`rails generate migration`は使用しない）

### バックグラウンド処理
- **キャッシュ**: Solid Cache（データベースバックド）
- **ジョブ**: Solid Queue（データベースバックドActive Job）
- **WebSocket**: Solid Cable（データベースバックドAction Cable）

## コード構成パターン

### APIコントローラー
- **名前空間**: `Api::`
- **配置**: `app/controllers/api/`
- **ベースクラス**: `ApplicationController`
- **パターン**: JSONを返すRESTfulリソースコントローラー

例:
```ruby
module Api
  class ReservationsController < ApplicationController
    def index
      reservations = Reservation.all
      render json: reservations
    end
  end
end
```

### モデル
- **ベースクラス**: `ApplicationRecord < ActiveRecord::Base`
- **配置**: `app/models/`
- **命名**: 単数形キャメルケース（例: `TmpMessage`）
- **テーブル命名**: 複数形スネークケース（例: `tmp_messages`）

### バックグラウンドジョブ
- **ベースクラス**: `ApplicationJob < ActiveJob::Base`
- **配置**: `app/jobs/`
- **キューバックエンド**: Solid Queue（データベースバックド）

### ルーティング
- APIルートは`/api`配下に名前空間化
- ヘルスチェックエンドポイントは`/up`（アプリが正常な場合200を返す）

## テスト戦略
- **フレームワーク**: RSpec
- **テスト配置**: `spec/`ディレクトリ配下でソース構造をミラー
- **命名**: `{source_file}_spec.rb`（例: `tmp_message_spec.rb`）
- **テスト実行**: 全テストは`bundle exec rspec`、単一テストはファイルパスを指定
- **補助ツール**:
  - FactoryBot: テストデータの生成
  - Faker: ダミーデータの生成
  - Shoulda Matchers: モデルのバリデーションやアソシエーションテスト用マッチャー

## 環境設定管理

### データベース設定の共通化
このプロジェクトでは、開発環境とCI環境のMySQL設定を`.env`ファイルで一元管理しています。

**設定ファイル:**
- `.env.development`: 開発環境用設定（Git管理対象）
  - Docker Composeが`env_file:`ディレクティブで自動読み込み
  - MySQL 8.0.35、パスワード認証を使用
- `.env.ci`: CI環境用設定（Git管理対象）
  - GitHub Actions workflowで`cat .env.ci >> $GITHUB_ENV`により読み込み
  - MySQL 8.0.35、パスワードなし認証を使用

**重要な原則:**
- MySQL設定（バージョン、認証方式）は開発環境とCI環境で統一
- `.env.development`と`.env.ci`、および`ci.yml`のMySQLサービス設定を同期
- 設定変更時は`.env.ci`と`ci.yml`の`services.mysql.image`を両方更新すること
  - 注: MySQLサービスはジョブ開始前に起動するため、imageバージョンは手動で同期が必要

## デプロイメント

### 環境変数
**開発環境（Docker Compose）:**
設定は`.env.development`で管理:
- `DATABASE_HOST`: MySQLホスト（db）
- `DATABASE_USERNAME`: MySQLユーザー名（root）
- `DATABASE_PASSWORD`: MySQLパスワード（password）
- `MYSQL_ROOT_PASSWORD`: MySQLルートパスワード（password）
- `MYSQL_DATABASE`: データベース名（app_development）

**CI環境（GitHub Actions）:**
設定は`.env.ci`で管理（`.github/workflows/ci.yml`で読み込み）:
- `DATABASE_HOST`: MySQLホスト（127.0.0.1）
- `DATABASE_USERNAME`: MySQLユーザー名（root）
- `DATABASE_PASSWORD`: MySQLパスワード（空）
- `RAILS_ENV`: Rails環境（test）

注: MySQLサービスの設定（`image: mysql:8.0.35`、`MYSQL_ALLOW_EMPTY_PASSWORD`）は
GitHub Actionsの制限により`ci.yml`内で直接定義

**本番環境（Render + Aiven MySQL）:**
- `DATABASE_URL`: SSLを含む完全なデータベースURL（形式: `mysql2://user:pass@host:port/database?ssl-mode=REQUIRED`）
- `RAILS_ENV`: Rails環境（例: production）
- `RAILS_MASTER_KEY`: 認証情報暗号化用のマスターキー

### デプロイコマンド
```bash
kamal setup    # 初期デプロイメントセットアップ
kamal deploy   # アプリケーションデプロイ
```

## 重要な規約

### Ridgepoleスキーマ定義
スキーマ変更は必ず`db/Schemafile`を編集してください。例:
```ruby
create_table "tmp_messages", force: :cascade do |t|
  t.string "content", null: false
  t.timestamps
end
```

### コードスタイル
- RuboCop Rails Omakaseスタイルガイドに従う（`.rubocop.yml`）
- コミット前に`bin/rubocop`を実行
- 可能な限り`bin/rubocop -a`で自動修正

### セキュリティ
- デプロイ前にBrakemanセキュリティスキャンを実行
- CI/CDでのすべてのセキュリティ警告をレビュー

### ファイル命名
- モデル: `snake_case.rb`（例: `tmp_message.rb`）
- コントローラー: `{resource}_controller.rb`（例: `tmp_messages_controller.rb`）
- RSpecテスト: `{source_file}_spec.rb`（例: `tmp_message_spec.rb`）
- FactoryBot: `{model_name}.rb`（例: `tmp_messages.rb`、配置: `spec/factories/`）
- RBS型定義: `{source_file}.rbs`（例: `tmp_message.rbs`、配置: `sig/`）

### RBS型定義の運用
- **配置**: `sig/`ディレクトリ配下でソース構造をミラー
  - モデル: `sig/models/`
  - コントローラー: `sig/controllers/`
  - その他: ソースと同じディレクトリ構造
- **更新タイミング**: クラス/メソッド変更時は同時に型定義を更新
- **型チェック**: コミット前に`docker compose exec web bin/typecheck`を実行
- **CI/CD**: 型チェックをCIパイプラインに組み込み（推奨）

## 技術スタック

- **Ruby**: 3.4.6
- **Rails**: 8.0.3（APIモード）
- **データベース**: MySQL 8+（Ridgepoleで管理）
- **Webサーバー**: Puma
- **コンテナ化**: Docker
- **オーケストレーション**: Kamal
- **型システム**: RBS + Steep（静的型チェック）
