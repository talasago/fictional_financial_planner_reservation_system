# プロジェクト構造

## ルートディレクトリ構成

```
fictional_financial_planner_reservation_system/
├── app/              # アプリケーションコード (models、controllers、jobs、mailers)
├── bin/              # 実行可能スクリプト (rails、setupなど)
├── config/           # アプリケーション設定
├── db/               # データベースファイル (schema、seeds、Schemafile)
├── lib/              # カスタムライブラリとモジュール
├── log/              # アプリケーションログ
├── public/           # 直接配信される静的ファイル
├── storage/          # Active Storageファイル (使用時)
├── test/             # テストスイート
├── tmp/              # 一時ファイル
├── vendor/           # サードパーティコード (bundle install --pathで配置されたgem)
├── .claude/          # Claude Code設定とコマンド
├── .devcontainer/    # 開発コンテナ設定
├── .github/          # GitHub Actionsワークフロー
├── .kamal/           # Kamalデプロイ設定
├── Dockerfile        # Dockerコンテナ定義
├── Gemfile           # Ruby依存関係
└── README.md         # プロジェクトドキュメント
```

## サブディレクトリ構造

### `/config` - 設定

```
config/
├── environments/         # 環境固有の設定
│   ├── development.rb
│   ├── production.rb
│   └── test.rb
├── initializers/         # フレームワーク初期化コード
│   ├── cors.rb
│   ├── filter_parameter_logging.rb
│   └── inflections.rb
├── application.rb        # メインアプリケーション設定
├── boot.rb              # Bootsnap設定
├── database.yml         # データベース設定
├── environment.rb       # 環境読み込み
├── puma.rb              # Puma Webサーバー設定
└── routes.rb            # URLルーティング定義
```

### `/db` - データベース

```
db/
├── Schemafile           # Ridgepole宣言的スキーマ定義
├── schema.rb            # Railsスキーマ (Schemafileから生成)
└── seeds.rb             # 開発用シードデータ
```

### `/spec` - テストスイート

```
spec/
├── controllers/         # コントローラーテスト
├── models/              # モデルテスト
├── requests/            # リクエストテスト（統合テスト）
├── factories/           # FactoryBotファクトリ定義
├── support/             # テストサポートファイル
├── spec_helper.rb       # RSpec基本設定
└── rails_helper.rb      # Rails環境設定
```

## コード組織パターン

### APIコントローラー

- **名前空間**: `API::`
- **配置**: `app/controllers/api/`
- **ベースクラス**: `ApplicationController`
- **パターン**: JSONレスポンスを返すRESTfulリソースコントローラー

例:
```ruby
class Api::ReservationsController < ApplicationController
  # GET /api/reservations
  def index
    reservations = Reservation.all
    render json: reservations
  end
end
```

### モデル

- **ベースクラス**: `ApplicationRecord < ActiveRecord::Base`
- **配置**: `app/models/`
- **命名**: 単数形、キャメルケース (例: `TmpMessage`)
- **データベーステーブル**: 複数形、スネークケース (例: `tmp_messages`)

### ジョブ

- **ベースクラス**: `ApplicationJob < ActiveJob::Base`
- **配置**: `app/jobs/`
- **キューバックエンド**: Solid Queue (データベースバックド)
- **パターン**: 時間のかかる処理のバックグラウンド実行

### データベーススキーマ

- **管理**: Ridgepole (宣言的DSL)
- **定義**: `db/Schemafile`
- **変更適用**: `bin/rails db:ridgepole:apply`
- **規約**: Railsマイグレーションの代わりにRidgepole DSLを使用

例:
```ruby
create_table "tmp_messages", force: :cascade do |t|
  t.string "content", null: false
  t.timestamps
end
```

## ファイル命名規則

### Rubyファイル
- **モデル**: `snake_case.rb` (例: `tmp_message.rb`)
- **コントローラー**: `{resource}_controller.rb` (例: `tmp_messages_controller.rb`)
- **ジョブ**: `{action}_job.rb` (例: `send_notification_job.rb`)
- **クラス**: ファイル名に対応するキャメルケース (例: `TmpMessage`、`TmpMessagesController`)

### 設定ファイル
- **YAML**: `snake_case.yml` (例: `database.yml`)
- **Ruby設定**: `snake_case.rb` (例: `application.rb`)
- **Docker**: `Dockerfile` (大文字始まり)
- **ドットファイル**: `.filename` (例: `.rubocop.yml`)

### テストファイル
- **パターン**: `{source_file}_spec.rb`（例: `tmp_message_spec.rb`）
- **配置**: `spec/`ディレクトリ配下でソースファイル構造をミラー

### FactoryBotファイル
- **パターン**: `{model_name}.rb`（例: `tmp_messages.rb`）
- **配置**: `spec/factories/`ディレクトリ

## インポート組織

### require文
- フレームワークのrequireを最初に記述
- サードパーティgemを次に記述
- アプリケーションコードを最後に記述
- 各グループ内でアルファベット順

例:
```ruby
require "rails/all"          # フレームワーク
require "sidekiq"            # サードパーティ (使用する場合)
require_relative "boot"      # アプリケーション
```

### 自動読み込み
- Railsは`app/`ディレクトリ配下のファイルを自動的に読み込む
- 明示的なrequireは`lib/`または非標準パスでのみ必要
- 自動クラス読み込みのためにRails命名規則に従う

## 主要なアーキテクチャ原則

### API-First設計
- すべてのエンドポイントはJSONを返す
- RESTfulリソースルーティング
- 必要に応じて名前空間によるバージョニング (`/api/v1/...`)
- レスポンスにはHTTPステータスコードを使用
- セッション管理による簡易認証（Cookie-based sessions）

### データベーススキーマ管理
- すべてのスキーマ変更にRidgepoleを使用 (Railsマイグレーションは不使用)
- `db/Schemafile`での宣言的スキーマ
- すべての変更は冪等性を保つ
- スキーマ変更はコードレビュー対象

### バックグラウンド処理
- 非同期操作にはActive Jobを使用
- 永続化にはSolid Queueを使用
- ジョブクラスは焦点を絞り、テスト可能に保つ

### 設定
- シークレットと環境固有の設定には環境変数を使用
- 暗号化されたシークレットにはRails credentials (環境変数を使用しない場合)
- 静的な設定にはYAML

### テスト
- すべてのモデルとコントローラーのテストを記述
- テストデータにはFactoryBotを使用
- 重要なユーザーフローにはリクエストテスト（request specs）を実施
- ビジネスロジックにテストカバレッジを確保
- モデルのバリデーションとアソシエーションテストにはShouldaMatchersを活用

### コード品質
- RuboCop Rails Omakaseスタイルガイドに従う
- デプロイ前にBrakemanでセキュリティチェックを実行
- CI/CDですべてのコード品質ツール出力をレビュー

### デプロイメント
- コンテナ化にはDockerを使用
- オーケストレーションにはKamalを使用
- 監視用のヘルスチェックエンドポイント (`/up`)
- 環境ベースの設定 (development、test、production)
