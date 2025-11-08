# 技術設計書

## 概要

本機能は、ファイナンシャルプランナー（FP）予約システムのバックエンドAPIを提供する。既存のRails 8.0.3 API専用アプリケーションに対し、ユーザー管理、FP管理、予約枠管理、予約管理の4つの主要ドメインを追加する。

**目的:** ユーザーとファイナンシャルプランナー間の相談予約を管理するRESTful APIを提供し、シームレスな予約体験を実現する。

**ユーザー:**
- 一般ユーザー: FPとの相談予約を検索・作成・閲覧する
- ファイナンシャルプランナー: 予約枠を管理し、予約を確認する
- フロントエンドアプリケーション開発者: APIを利用してWebやモバイルアプリケーションを構築する

**影響:** 現在の空のAPIアプリケーション（`/api`名前空間のみ定義済み）に対し、4つの新規ドメインモデル、9つのAPIエンドポイント、認証ミドルウェアを追加する。

### 目標

- ユーザーとFPの登録・認証機能の提供
- 営業時間ルールに準拠した予約枠管理機能の実装
- 競合を防ぐ予約作成ロジックの実装
- 一貫性のあるJSON APIレスポンス形式の確立
- RSpec、FactoryBot、Shoulda Matchersを用いた包括的なテスト戦略の構築

### 非目標

- パスワードベース認証（将来的な拡張として検討）
- 予約のキャンセル・変更機能（本フェーズでは対象外）
- 通知機能（メール・プッシュ通知）
- 複数拠点・複数FPの一括検索機能
- 決済機能との統合

## アーキテクチャ

### 既存アーキテクチャの分析

**現在の構成:**
- Rails 8.0.3 API専用モード（`config.api_only = true`）
- モジュール名: `Workspace`
- データベース: MySQL 8+ with Ridgepole（宣言的スキーマ管理）
- バックグラウンド処理: Solid Queue（未使用、将来的な拡張用）
- APIルーティング: `/api`名前空間が定義済み、エンドポイントは未実装

**保持する既存パターン:**
- `ApplicationController < ActionController::API`をベースコントローラーとして使用
- `ApplicationRecord < ActiveRecord::Base`をベースモデルとして使用
- Ridgepole（`db/Schemafile`）によるスキーマ管理（マイグレーション不使用）
- `/api`名前空間下のRESTfulルーティング
- RSpecベースのテスト構成

**新規追加コンポーネント:**
- 4つのドメインモデル: `User`, `FinancialPlanner`, `TimeSlot`, `Reservation`
- 4つのAPIコントローラー: `UsersController`, `FinancialPlannersController`, `TimeSlotsController`, `ReservationsController`
- 認証機能: セッションベース認証ミドルウェア（`ApplicationController`に追加）
- バリデーション: モデルレイヤーでのビジネスルール実装
- カスタムバリデーター: 営業時間検証用（`TimeSlotValidator`）

### 高レベルアーキテクチャ

```mermaid
graph TB
    Client[クライアント<br/>Web/Mobile App]

    subgraph "Rails API Application"
        Routes[ルーター<br/>/api/*]
        Auth[認証ミドルウェア<br/>ApplicationController]

        subgraph "Presentation Layer"
            UC[UsersController]
            FPC[FinancialPlannersController]
            TSC[TimeSlotsController]
            RC[ReservationsController]
        end

        subgraph "Use Case Layer"
            AS_CR[CreateReservation<br/>ApplicationService]
        end

        subgraph "Domain Layer"
            subgraph "Value Objects"
                BH[BusinessHours]
            end

            subgraph "Aggregates & Entities"
                U[User]
                FP[FinancialPlanner]
                TS[TimeSlot]
                R[Reservation<br/>集約ルート]
            end

            subgraph "Validators"
                TSV[TimeSlotValidator]
            end
        end
    end

    DB[(MySQL<br/>Ridgepole管理)]

    Client --> Routes
    Routes --> Auth
    Auth --> UC
    Auth --> FPC
    Auth --> TSC
    Auth --> RC

    RC --> AS_CR
    AS_CR --> R

    UC --> U
    FPC --> FP
    TSC --> TS

    TSV --> BH
    TS --> TSV
    R --> TS
    R --> U
    TS --> FP

    U --> DB
    FP --> DB
    TS --> DB
    R --> DB
```

**アーキテクチャ統合:**
- **保持される既存パターン:** API専用モード、Ridgepoleスキーマ管理、RSpecテスト構成、`/api`名前空間
- **新規コンポーネントの根拠:**
  - 4つのドメインモデルは要件の主要エンティティに対応
  - カスタムバリデーターは複雑な営業時間ルールをカプセル化
  - セッションベース認証は既存のRails機構を活用しシンプルに実装
- **技術スタック整合性:** Ruby 3.4.6、Rails 8.0.3、MySQL 8+、RSpec、FactoryBot、Shoulda Matchersという確立されたスタックを踏襲
- **ステアリング準拠:** `structure.md`, `tech.md`, `product.md`で定義されたRails API専用設計、Ridgepole管理、RESTful設計原則に完全準拠

## 技術スタック整合性

本機能は既存の技術スタックに完全に準拠し、新規依存関係を導入しない。

**既存スタックとの整合性:**
- **Ruby 3.4.6 & Rails 8.0.3:** 標準的なActive RecordモデルとAction Controllerを使用
- **MySQL 8+ with Ridgepole:** `db/Schemafile`への宣言的スキーマ定義を追加
- **RSpec & FactoryBot & Shoulda Matchers:** 既存のテストインフラを拡張
- **Puma Webサーバー:** 設定変更なし
- **Solid Cache/Queue/Cable:** 本フェーズでは未使用、将来的な通知機能実装時に活用

**新規導入ライブラリ:**
なし（すべて既存のRails標準機能とインストール済みgemで実装可能）

### 主要設計決定

#### 決定1: セッションベース認証（パスワードレス）

**決定:** Cookie-basedセッションによるパスワードレス認証を実装

**コンテキスト:** 要件1.3「ユーザーIDでログイン、パスワード不要」という簡易認証要求に対応する必要がある

**代替案:**
1. **JWT（JSON Web Token）:** ステートレス、フロントエンド向き、実装複雑
2. **OAuth2/OpenID Connect:** 外部認証プロバイダー、本要件にはオーバースペック
3. **セッションベース（選択）:** Rails標準機能、シンプル、開発速度優先

**選択アプローチ:**
Railsの`session`ストアを使用し、`ApplicationController`に`current_user`と`current_financial_planner`ヘルパーメソッドを実装。ログイン時にユーザーIDまたはFP IDをセッションに保存する。

**根拠:**
- Rails標準機能で追加依存なし
- 要件の「パスワードレス認証」に完全対応
- 初期開発フェーズに適したシンプルさ
- 将来的なOAuth統合への移行パスが明確

**トレードオフ:**
- **獲得:** 実装速度、メンテナンス容易性、デバッグ容易性
- **犠牲:** スケーラビリティ（セッションストア依存）、マイクロサービス間認証の柔軟性

#### 決定2: カスタムバリデーターによる営業時間ルール実装

**決定:** `TimeSlotValidator`クラスを実装し、ActiveModelバリデーションとして営業時間ルールを検証

**コンテキスト:** 要件2.2〜2.5で定義された複雑な営業時間ルール（平日10:00-18:00、土曜11:00-15:00、日曜休業、30分刻み）を強制する必要がある

**代替案:**
1. **モデル内バリデーション:** `TimeSlot`モデルに直接記述、テスト困難、再利用不可
2. **サービスオブジェクト:** ビジネスロジック分離、本要件には過剰
3. **カスタムバリデーター（選択）:** ActiveModel統合、テスト容易、再利用可能

**選択アプローチ:**
`app/validators/time_slot_validator.rb`を作成し、`ActiveModel::Validator`を継承。曜日判定、時間範囲チェック、30分間隔検証ロジックをカプセル化。

**根拠:**
- ActiveModelとの自然な統合
- 単体テストが容易（モデルから独立）
- 将来的な営業時間ルール変更に対する柔軟性
- Railsの規約に準拠

**トレードオフ:**
- **獲得:** テスト容易性、保守性、再利用性、関心の分離
- **犠牲:** クラス数の増加（軽微）

#### 決定3: 楽観的ロック無し、データベース制約による予約競合防止

**決定:** `time_slots`テーブルに`reserved`ブール値カラムを追加し、データベーストランザクションとユニーク制約で予約競合を防止

**コンテキスト:** 要件3.3「既に予約済みの枠を予約しようとした場合、HTTP 409で拒否」という同時実行制御要求に対応

**代替案:**
1. **楽観的ロック（`lock_version`）:** Active Record標準、競合検出が遅延、UX影響大
2. **悲観的ロック（`SELECT FOR UPDATE`）:** デッドロック懸念、複雑性増
3. **データベース制約+トランザクション（選択）:** データ整合性をDB層で保証、シンプル

**選択アプローチ:**
1. `time_slots.reserved`カラム（デフォルト`false`）を追加
2. `Reservation`作成時にトランザクション内で`TimeSlot#reserved`を`true`に更新
3. `TimeSlot`モデルに`validates :reserved, uniqueness: { scope: [:financial_planner_id, :start_time] }`を追加

**根拠:**
- データ整合性がデータベース層で保証される
- アプリケーションロジックがシンプル
- MySQLのトランザクション分離レベル（READ COMMITTED）で十分
- 予約ボリュームが中規模想定（大規模には別途対策必要）

**トレードオフ:**
- **獲得:** データ整合性の確実性、実装のシンプルさ、デバッグ容易性
- **犠牲:** 超高負荷時のパフォーマンス（本要件では許容範囲）

#### 決定4: バリューオブジェクトによる営業時間ルールのカプセル化

**決定:** `Domain::ValueObjects::BusinessHours`バリューオブジェクトを導入し、営業時間の知識を1箇所に集約

**コンテキスト:** 決定2で`TimeSlotValidator`を導入したが、営業時間ルールが定数として散在し、将来の変更（祝日対応、営業時間変更など）に対する拡張性が限定的

**代替案:**
1. **バリデーター内に直接実装（現状）:** シンプルだが営業時間ルールの再利用が困難
2. **設定ファイル（YAML/JSON）:** 動的変更可能だが、ロジックとデータの分離が曖昧
3. **バリューオブジェクト（選択）:** DDDパターン、不変性と再利用性を両立

**選択アプローチ:**
`app/domain/value_objects/business_hours.rb`を作成し、営業時間判定ロジックをカプセル化。`TimeSlotValidator`はこのバリューオブジェクトに委譲する。

**根拠:**
- ビジネスルール（営業時間）が1箇所に集約され、保守性向上
- 不変オブジェクトとして実装し、スレッドセーフ
- 他のコンテキスト（予約検索フィルター、レポート生成など）でも再利用可能
- DDDのバリューオブジェクトパターンに準拠

**トレードオフ:**
- **獲得:** 保守性、再利用性、テスト容易性、ドメイン知識の明示化
- **犠牲:** クラス数の増加（軽微）

#### 決定5: 集約ルートによる不変条件の保証

**決定:** `Reservation`モデルを集約ルートとして強化し、`TimeSlot.reserved`状態の整合性をドメインモデル層で保証

**コンテキスト:** 現在の設計では「`reserved: true` ⇔ `reservation`が存在」という不変条件の維持がコントローラー層の責任となっており、データ整合性リスクが存在

**代替案:**
1. **コントローラー層で管理（現状）:** シンプルだが整合性保証が弱い
2. **データベーストリガー:** 整合性は確実だがアプリケーションロジックがDB層に漏洩
3. **集約ルート（選択）:** DDDパターン、ドメインモデルが不変条件を保証

**選択アプローチ:**
1. `Reservation`に`create_with_time_slot!`クラスメソッドを追加し、予約作成とバリデーションを集約
2. `after_create`/`after_destroy`コールバックで`TimeSlot.reserved`の自動更新を実装
3. `TimeSlot`の状態変更を`Reservation`のライフサイクルに完全に連動

**根拠:**
- データ整合性の保証がドメインモデル層に移動し、コントローラーがシンプルに
- 将来の予約キャンセル機能実装時、`Reservation#destroy`で自動的に`reserved: false`に戻る
- DDDの集約パターンに準拠し、トランザクション境界が明確

**トレードオフ:**
- **獲得:** データ整合性の確実性、ドメインロジックの集約、将来の拡張性
- **犠牲:** ActiveRecordコールバックへの依存（Rails標準パターンのため許容範囲）

#### 決定6: アプリケーションサービスによるユースケース調整

**決定:** ユースケース層に`UseCases::ApplicationServices`名前空間を導入し、コントローラーをHTTP層の責任に集中させる

**コンテキスト:** コントローラーがHTTP処理、トランザクション管理、ビジネスロジック呼び出しを混在させ、単一責任原則違反とテストの困難さが存在

**代替案:**
1. **Fat Controller（従来のRailsパターン）:** シンプルだがテストとメンテナンスが困難
2. **Interactorパターン（gem使用）:** 外部依存増加、学習コスト高
3. **アプリケーションサービス（選択）:** クリーンアーキテクチャのユースケース層に相当

**選択アプローチ:**
1. `app/use_cases/application_services/`ディレクトリを作成
2. `UseCases::ApplicationServices::Reservations::CreateReservation`などのクラスでユースケースをカプセル化
3. コントローラーはHTTPリクエスト/レスポンス処理のみ担当、ビジネスロジックはアプリケーションサービスに委譲

**根拠:**
- コントローラーがHTTP層の責任に集中し、単一責任原則に準拠
- ビジネスロジックの単体テストがHTTP層から独立
- トランザクション境界がアプリケーションサービス層で明確化
- 将来的に非HTTP経由（バックグラウンドジョブ、CLIなど）からの再利用が容易

**トレードオフ:**
- **獲得:** テスト容易性、責任の分離、再利用性、クリーンアーキテクチャ準拠
- **犠牲:** クラス数の増加、従来のRailsパターンからの逸脱（学習コスト）

### クリーンアーキテクチャとDDDのエッセンス適用

本設計は、Railsの規約を尊重しつつ、クリーンアーキテクチャとDDDのエッセンスを適用する。

**レイヤー構成:**

```
app/
├── controllers/                    # プレゼンテーション層（HTTP）
│   └── api/
├── use_cases/                      # ユースケース層
│   └── application_services/       # アプリケーションサービス
│       └── reservations/
│           └── create_reservation.rb
├── domain/                         # ドメイン層
│   └── value_objects/
│       └── business_hours.rb
├── models/                         # ドメイン層（集約ルート、エンティティ）
│   ├── reservation.rb              # 集約ルート
│   ├── time_slot.rb
│   ├── user.rb
│   └── financial_planner.rb
└── validators/                     # ドメイン層（バリデーション）
    └── time_slot_validator.rb
```

**各層の責任:**

| 層 | 責任 | 例 |
|----|------|-----|
| **プレゼンテーション層** | HTTPリクエスト/レスポンス処理、認証、JSON変換 | `Api::ReservationsController` |
| **ユースケース層** | ユースケースの調整、トランザクション管理、例外変換 | `UseCases::ApplicationServices::Reservations::CreateReservation` |
| **ドメイン層** | ビジネスルール、不変条件の保証、ドメイン知識のカプセル化 | `Reservation`（集約ルート）、`Domain::ValueObjects::BusinessHours` |

**ActiveRecordの扱い:**

本設計では、Railsの規約を尊重し、**ActiveRecordモデルをドメインモデルとして活用**する。インフラ層（リポジトリパターン）は分離せず、ActiveRecordがドメインロジックとデータアクセスを兼ねる。

**理由:**
- Railsの規約から大きく逸脱しない
- チームの学習コストを抑える
- 現時点でデータアクセス層を交換する要件がない
- ActiveRecordを活用しつつ、十分にビジネスロジックをカプセル化可能

**DDD適用範囲:**
- **適用:** バリューオブジェクト、集約ルート、ユビキタス言語（ドメイン用語の統一）
- **部分適用:** エンティティ（ActiveRecordと統合）
- **非適用:** リポジトリパターン（ActiveRecordを活用）、ドメインイベント（将来的な拡張として検討）

## システムフロー

### 予約作成フロー

```mermaid
sequenceDiagram
    participant C as クライアント
    participant RC as ReservationsController
    participant AS as CreateReservation<br/>ApplicationService
    participant R as Reservation<br/>集約ルート
    participant TS as TimeSlot
    participant DB as データベース

    C->>RC: POST /api/reservations<br/>{user_id, time_slot_id}
    RC->>RC: 認証チェック<br/>(current_user存在確認)

    alt 未認証
        RC-->>C: 401 Unauthorized
    end

    RC->>AS: call(user, time_slot_id)
    AS->>DB: BEGIN TRANSACTION

    AS->>TS: TimeSlot.find(time_slot_id)

    alt TimeSlot不存在
        TS-->>AS: ActiveRecord::RecordNotFound
        AS-->>RC: TimeSlotNotFoundError
        RC-->>C: 404 Not Found
    end

    AS->>R: Reservation.create_with_time_slot!(user, time_slot)
    R->>R: time_slot.reserved?

    alt 既に予約済み
        R-->>AS: TimeSlotAlreadyReservedError
        AS->>DB: ROLLBACK
        AS-->>RC: TimeSlotNotAvailableError
        RC-->>C: 409 Conflict
    end

    R->>R: バリデーション実行

    alt バリデーション失敗
        R-->>AS: ValidationError
        AS->>DB: ROLLBACK
        AS-->>RC: ValidationError
        RC-->>C: 422 Unprocessable Entity
    end

    R->>DB: INSERT INTO reservations
    R->>R: after_create callback
    R->>TS: update_column(reserved: true)
    TS->>DB: UPDATE time_slots
    AS->>DB: COMMIT
    AS-->>RC: reservation
    RC-->>C: 201 Created<br/>予約レスポンス
```

### 予約枠作成・営業時間検証フロー

```mermaid
flowchart TD
    Start([POST /api/time_slots]) --> Auth{認証済み<br/>FP?}
    Auth -->|No| Unauth[401 Unauthorized]
    Auth -->|Yes| Parse[パラメータ解析<br/>start_time, fp_id]

    Parse --> CreateTS[TimeSlot.new<br/>start_time, fp_id]
    CreateTS --> Validate[TimeSlotValidator<br/>実行]

    Validate --> CheckDay{曜日判定}
    CheckDay -->|日曜日| RejectSunday[バリデーションエラー<br/>Sunday not allowed]
    CheckDay -->|平日| CheckWeekdayTime{時刻チェック<br/>10:00-17:30?}
    CheckDay -->|土曜日| CheckSaturdayTime{時刻チェック<br/>11:00-14:30?}

    CheckWeekdayTime -->|No| RejectTime[バリデーションエラー<br/>Invalid time]
    CheckWeekdayTime -->|Yes| CheckInterval{30分刻み<br/>00分/30分?}
    CheckSaturdayTime -->|No| RejectTime
    CheckSaturdayTime -->|Yes| CheckInterval

    CheckInterval -->|No| RejectInterval[バリデーションエラー<br/>Invalid interval]
    CheckInterval -->|Yes| CheckDuplicate{重複チェック<br/>同一FP・時刻?}

    CheckDuplicate -->|重複あり| Conflict[422 Unprocessable Entity<br/>Duplicate time slot]
    CheckDuplicate -->|なし| Save[DB保存<br/>time_slots INSERT]

    Save --> Success[201 Created<br/>予約枠レスポンス]

    RejectSunday --> Error[422 Unprocessable Entity]
    RejectTime --> Error
    RejectInterval --> Error
    Unauth --> End([終了])
    Conflict --> End
    Error --> End
    Success --> End
```

## 要件トレーサビリティ

| 要件 | 要件概要 | コンポーネント | インターフェース | フロー |
|------|---------|--------------|----------------|--------|
| 1.1 | ユーザー登録 | `User`, `UsersController` | `POST /api/users` | - |
| 1.2 | FP登録 | `FinancialPlanner`, `FinancialPlannersController` | `POST /api/financial_planners` | - |
| 1.3 | ログイン | `ApplicationController#login` | `POST /api/login` | - |
| 1.4 | ログアウト | `ApplicationController#logout` | `DELETE /api/logout` | - |
| 1.5 | 未認証アクセス拒否 | `ApplicationController#authenticate_request!` | すべての保護エンドポイント | - |
| 1.6 | プロフィール閲覧 | `UsersController#show`, `FinancialPlannersController#show` | `GET /api/users/:id`, `GET /api/financial_planners/:id` | - |
| 2.1-2.5 | 予約枠作成・検証 | `TimeSlot`, `TimeSlotValidator`, `TimeSlotsController` | `POST /api/time_slots` | 予約枠作成・営業時間検証フロー |
| 2.6-2.7 | 予約枠削除 | `TimeSlotsController#destroy`, `TimeSlot` | `DELETE /api/time_slots/:id` | - |
| 2.8 | 予約枠閲覧 | `TimeSlotsController#index` | `GET /api/time_slots?financial_planner_id=X` | - |
| 3.1 | 利用可能枠閲覧 | `TimeSlotsController#index` | `GET /api/time_slots?financial_planner_id=X&reserved=false` | - |
| 3.2-3.4 | 予約作成 | `Reservation`, `ReservationsController` | `POST /api/reservations` | 予約作成フロー |
| 3.5-3.6 | 予約閲覧 | `ReservationsController#index` | `GET /api/reservations?user_id=X`, `GET /api/reservations?financial_planner_id=X` | - |
| 3.7 | 予約詳細 | `ReservationsController#show` | `GET /api/reservations/:id` | - |
| 4.1-4.7 | APIレスポンス | すべてのコントローラー | すべてのエンドポイント | - |
| 5.1-5.7 | データ検証 | すべてのモデル | モデルバリデーション | - |

## コンポーネントとインターフェース

### ドメイン層コンポーネント

#### Domain::ValueObjects::BusinessHours（バリューオブジェクト）

**責任と境界**
- **主要責任:** 営業時間ルールのカプセル化と判定ロジックの提供
- **ドメイン境界:** 営業時間ビジネスルール
- **データ所有権:** なし（不変オブジェクト、状態を持たない）
- **トランザクション境界:** なし（純粋関数）

**依存関係**
- **インバウンド:** `TimeSlotValidator`
- **アウトバウンド:** なし
- **外部:** なし

**契約定義**

**バリューオブジェクトインターフェース:**
```ruby
# app/domain/value_objects/business_hours.rb
module Domain
  module ValueObjects
    class BusinessHours
      WEEKDAY_RANGE = (10..17).freeze
      SATURDAY_RANGE = (11..14).freeze
      VALID_MINUTES = [0, 30].freeze

      # @param datetime [Time, DateTime] 判定対象の日時
      def initialize(datetime)
        @datetime = datetime
        freeze  # 不変性を保証
      end

      # 営業時間内か判定
      # @return [Boolean] 営業時間内ならtrue
      def available?
        return false if sunday?
        return false unless valid_interval?
        weekday? ? weekday_hours? : saturday_hours?
      end

      # エラーメッセージを取得
      # @return [String] バリデーションエラーメッセージ
      def error_message
        return "cannot be on Sunday" if sunday?
        return "must be at 00 or 30 minutes" unless valid_interval?
        weekday? ? "must be between 10:00 and 17:30 on weekdays" : "must be between 11:00 and 14:30 on Saturday"
      end

      # クラスメソッドでの利用
      # @param datetime [Time, DateTime] 判定対象の日時
      # @return [Boolean] 営業時間内ならtrue
      def self.available?(datetime)
        new(datetime).available?
      end

      private

      def sunday?
        @datetime.wday == 0
      end

      def weekday?
        (1..5).include?(@datetime.wday)
      end

      def valid_interval?
        VALID_MINUTES.include?(@datetime.min)
      end

      def weekday_hours?
        WEEKDAY_RANGE.include?(@datetime.hour)
      end

      def saturday_hours?
        SATURDAY_RANGE.include?(@datetime.hour)
      end
    end
  end
end
```

**事前条件:**
- `datetime`が`Time`または`DateTime`型オブジェクト

**事後条件:**
- `available?`はブール値を返す
- `error_message`は営業時間外の場合のみ呼び出されることを想定

**不変条件:**
- インスタンス作成後、状態は変更されない（`freeze`により保証）
- 同じ`datetime`に対して、常に同じ結果を返す（純粋関数）

**バリューオブジェクトの特性:**
- **不変性:** `freeze`により変更不可
- **等価性:** 同じ日時なら同じ結果（状態を持たないため、インスタンス比較は不要）
- **副作用なし:** 純粋関数として実装

### ユースケース層コンポーネント

#### UseCases::ApplicationServices::Reservations::CreateReservation

**責任と境界**
- **主要責任:** 予約作成ユースケースの調整とトランザクション管理
- **ドメイン境界:** ユースケース層（アプリケーション層）
- **データ所有権:** なし（ドメインモデルに委譲）
- **トランザクション境界:** 予約作成全体を単一トランザクションで管理

**依存関係**
- **インバウンド:** `Api::ReservationsController`
- **アウトバウンド:** `Reservation`モデル、`TimeSlot`モデル
- **外部:** なし

**契約定義**

**アプリケーションサービスインターフェース:**
```ruby
# app/use_cases/application_services/reservations/create_reservation.rb
module UseCases
  module ApplicationServices
    module Reservations
      class CreateReservation
        # 予約を作成する
        # @param user [User] 予約するユーザー
        # @param time_slot_id [Integer] 予約枠ID
        # @return [Reservation] 作成された予約
        # @raise [TimeSlotNotFoundError] 予約枠が存在しない
        # @raise [TimeSlotNotAvailableError] 予約枠が既に予約済み
        def call(user:, time_slot_id:)
          ActiveRecord::Base.transaction do
            time_slot = TimeSlot.find(time_slot_id)
            Reservation.create_with_time_slot!(user: user, time_slot: time_slot)
          end
        rescue ActiveRecord::RecordNotFound
          raise TimeSlotNotFoundError, "TimeSlot with id #{time_slot_id} not found"
        rescue Reservation::TimeSlotAlreadyReservedError
          raise TimeSlotNotAvailableError, "TimeSlot is already reserved"
        end

        class TimeSlotNotFoundError < StandardError; end
        class TimeSlotNotAvailableError < StandardError; end
      end
    end
  end
end
```

**事前条件:**
- `user`が有効な`User`オブジェクト
- `time_slot_id`が整数値

**事後条件:**
- 成功時、`Reservation`オブジェクトが返される
- 成功時、対応する`TimeSlot.reserved`が`true`に更新される
- 失敗時、適切な例外が発生し、トランザクションはロールバックされる

**トランザクション境界:**
- `call`メソッド全体が単一のデータベーストランザクション

**例外変換:**
- `ActiveRecord::RecordNotFound` → `TimeSlotNotFoundError`（ドメイン例外）
- `Reservation::TimeSlotAlreadyReservedError` → `TimeSlotNotAvailableError`（ドメイン例外）

### 認証・セッション管理

#### ApplicationController（拡張）

**責任と境界**
- **主要責任:** すべてのAPIコントローラーの基底クラスとして、認証・セッション管理機能を提供
- **ドメイン境界:** 横断的関心事（認証）
- **データ所有権:** セッションデータ（`session[:user_id]`, `session[:financial_planner_id]`）
- **トランザクション境界:** なし（セッション操作はRailsが管理）

**依存関係**
- **インバウンド:** すべてのAPIコントローラー（`UsersController`, `FinancialPlannersController`, `TimeSlotsController`, `ReservationsController`）
- **アウトバウンド:** `User`モデル、`FinancialPlanner`モデル
- **外部:** Railsセッションストア（デフォルトでCookieStore）

**契約定義**

**サービスインターフェース:**
```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::API
  include ActionController::Cookies  # API modeでもCookie使用

  # 現在ログイン中のユーザーを取得
  # @return [User, nil] ログイン中のユーザー、またはnil
  def current_user
    @current_user ||= User.find_by(id: session[:user_id]) if session[:user_id]
  end

  # 現在ログイン中のFPを取得
  # @return [FinancialPlanner, nil] ログイン中のFP、またはnil
  def current_financial_planner
    @current_financial_planner ||= FinancialPlanner.find_by(id: session[:financial_planner_id]) if session[:financial_planner_id]
  end

  # 認証必須エンドポイント用フィルター
  # @raise [ActionController::UnauthorizedError] 未認証の場合401を返す
  def authenticate_user!
    render json: { error: 'Unauthorized' }, status: :unauthorized unless current_user || current_financial_planner
  end
end
```

**事前条件:**
- セッションストアが有効（`config.session_store`が設定済み）

**事後条件:**
- `authenticate_user!`呼び出し後、`current_user`または`current_financial_planner`が非nilであることが保証される

**不変条件:**
- 1つのセッションで`current_user`と`current_financial_planner`の両方が同時に存在しない

### ユーザー管理ドメイン

#### User（モデル）

**責任と境界**
- **主要責任:** 一般ユーザーのデータ管理と予約の所有
- **ドメイン境界:** ユーザー管理サブドメイン
- **データ所有権:** ユーザープロフィール情報（`name`）、関連する予約
- **トランザクション境界:** ユーザー作成・更新は単一トランザクション

**依存関係**
- **インバウンド:** `UsersController`, `ReservationsController`, `ApplicationController`
- **アウトバウンド:** `Reservation`（has_many関連）
- **外部:** なし

**契約定義**

**データモデル契約:**
```ruby
# app/models/user.rb
class User < ApplicationRecord
  has_many :reservations, dependent: :destroy

  validates :name, presence: true, length: { maximum: 255 }
end
```

**バリデーション:**
- `name`: 必須、最大255文字

**状態管理:**
- **状態:** Active（削除機能は本フェーズ対象外）
- **永続化:** `users`テーブル
- **同時実行:** 楽観的ロック不要（競合リスク低）

#### UsersController

**責任と境界**
- **主要責任:** ユーザーのCRUD操作を提供するRESTful API
- **ドメイン境界:** ユーザー管理API
- **データ所有権:** なし（`User`モデルに委譲）
- **トランザクション境界:** 各アクションが独立したトランザクション

**依存関係**
- **インバウンド:** クライアントアプリケーション（HTTP経由）
- **アウトバウンド:** `User`モデル
- **外部:** なし

**契約定義**

**APIコントラクト:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/users | `{ "name": "田中太郎" }` | `{ "id": 1, "name": "田中太郎", "created_at": "..." }` | 422（バリデーションエラー） |
| GET | /api/users/:id | - | `{ "id": 1, "name": "田中太郎", "created_at": "..." }` | 404（未存在） |
| PUT | /api/users/:id | `{ "name": "田中花子" }` | `{ "id": 1, "name": "田中花子", "updated_at": "..." }` | 404, 422 |
| DELETE | /api/users/:id | - | `204 No Content` | 404 |

### FP管理ドメイン

#### FinancialPlanner（モデル）

**責任と境界**
- **主要責任:** ファイナンシャルプランナーのデータ管理と予約枠の所有
- **ドメイン境界:** FP管理サブドメイン
- **データ所有権:** FPプロフィール情報（`name`, `specialty`）、関連する予約枠と予約
- **トランザクション境界:** FP作成・更新は単一トランザクション

**依存関係**
- **インバウンド:** `FinancialPlannersController`, `TimeSlotsController`, `ReservationsController`, `ApplicationController`
- **アウトバウンド:** `TimeSlot`（has_many関連）、`Reservation`（through time_slots）
- **外部:** なし

**契約定義**

**データモデル契約:**
```ruby
# app/models/financial_planner.rb
class FinancialPlanner < ApplicationRecord
  has_many :time_slots, dependent: :destroy
  has_many :reservations, through: :time_slots

  validates :name, presence: true, length: { maximum: 255 }
  validates :specialty, presence: true, length: { maximum: 255 }
end
```

**バリデーション:**
- `name`: 必須、最大255文字
- `specialty`: 必須、最大255文字（例: "資産運用", "保険相談", "住宅ローン"）

**状態管理:**
- **状態:** Active（削除機能は本フェーズ対象外）
- **永続化:** `financial_planners`テーブル
- **同時実行:** 楽観的ロック不要

#### FinancialPlannersController

**責任と境界**
- **主要責任:** FPのCRUD操作を提供するRESTful API
- **ドメイン境界:** FP管理API
- **データ所有権:** なし（`FinancialPlanner`モデルに委譲）
- **トランザクション境界:** 各アクションが独立したトランザクション

**依存関係**
- **インバウンド:** クライアントアプリケーション（HTTP経由）
- **アウトバウンド:** `FinancialPlanner`モデル
- **外部:** なし

**APIコントラクト:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/financial_planners | `{ "name": "山田FP", "specialty": "資産運用" }` | `{ "id": 1, "name": "山田FP", "specialty": "資産運用", "created_at": "..." }` | 422 |
| GET | /api/financial_planners/:id | - | `{ "id": 1, "name": "山田FP", "specialty": "資産運用", ... }` | 404 |
| PUT | /api/financial_planners/:id | `{ "name": "山田花子FP" }` | `{ "id": 1, "name": "山田花子FP", ... }` | 404, 422 |
| DELETE | /api/financial_planners/:id | - | `204 No Content` | 404 |

### 予約枠管理ドメイン

#### TimeSlot（モデル）

**責任と境界**
- **主要責任:** 予約可能な時間枠のデータ管理と予約状態の追跡
- **ドメイン境界:** 予約枠管理サブドメイン
- **データ所有権:** 時間枠情報（`start_time`, `reserved`）
- **トランザクション境界:** 予約枠作成は単一トランザクション、予約作成時の`reserved`更新は予約トランザクションの一部

**依存関係**
- **インバウンド:** `TimeSlotsController`, `ReservationsController`
- **アウトバウンド:** `FinancialPlanner`（belongs_to関連）、`Reservation`（has_one関連）
- **外部:** なし

**契約定義**

**データモデル契約:**
```ruby
# app/models/time_slot.rb
class TimeSlot < ApplicationRecord
  belongs_to :financial_planner
  has_one :reservation, dependent: :destroy

  validates :start_time, presence: true
  validates :reserved, inclusion: { in: [true, false] }
  validates :start_time, uniqueness: { scope: :financial_planner_id, message: "already exists for this financial planner" }
  validates_with TimeSlotValidator

  # 終了時刻を計算（開始時刻 + 30分）
  def end_time
    start_time + 30.minutes
  end

  # 利用可能枠のみを取得
  scope :available, -> { where(reserved: false) }

  # 特定のFPの枠を取得
  scope :for_fp, ->(fp_id) { where(financial_planner_id: fp_id) }
end
```

**バリデーション:**
- `start_time`: 必須、FPごとに一意
- `reserved`: boolean（デフォルト`false`）
- カスタムバリデーション: `TimeSlotValidator`による営業時間ルール検証

**状態管理:**
- **状態:** Available（`reserved: false`）、Reserved（`reserved: true`）
- **状態遷移:** Available → Reserved（予約作成時）
- **永続化:** `time_slots`テーブル
- **同時実行:** `reserved`更新時はトランザクションで保護

#### TimeSlotValidator（カスタムバリデーター）

**責任と境界**
- **主要責任:** `TimeSlot`モデルのバリデーション調整（`BusinessHours`に委譲）
- **ドメイン境界:** バリデーション層
- **データ所有権:** なし（ステートレス）
- **トランザクション境界:** なし（バリデーション処理のみ）

**依存関係**
- **インバウンド:** `TimeSlot`モデル
- **アウトバウンド:** `Domain::ValueObjects::BusinessHours`
- **外部:** なし

**契約定義**

**バリデーションロジック（簡素化版）:**
```ruby
# app/validators/time_slot_validator.rb
class TimeSlotValidator < ActiveModel::Validator
  def validate(record)
    return if record.start_time.blank?

    business_hours = Domain::ValueObjects::BusinessHours.new(record.start_time)

    unless business_hours.available?
      record.errors.add(:start_time, business_hours.error_message)
    end
  end
end
```

**事前条件:**
- `record.start_time`が`Time`型オブジェクト

**事後条件:**
- 営業時間ルール違反時、`record.errors`にエラーメッセージが追加される

**不変条件:**
- バリデーター自身はステートレス

#### TimeSlotsController

**責任と境界**
- **主要責任:** 予約枠のCRUD操作を提供するRESTful API
- **ドメイン境界:** 予約枠管理API
- **データ所有権:** なし（`TimeSlot`モデルに委譲）
- **トランザクション境界:** 各アクションが独立したトランザクション（`destroy`アクションは予約存在時に拒否）

**依存関係**
- **インバウンド:** クライアントアプリケーション（HTTP経由）
- **アウトバウンド:** `TimeSlot`モデル、`FinancialPlanner`モデル
- **外部:** なし

**APIコントラクト:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/time_slots | `{ "financial_planner_id": 1, "start_time": "2025-11-10T10:00:00+09:00" }` | `{ "id": 1, "financial_planner_id": 1, "start_time": "...", "reserved": false }` | 422（営業時間外・重複） |
| GET | /api/time_slots | クエリパラメータ: `financial_planner_id`, `reserved` | `[{ "id": 1, ... }, { "id": 2, ... }]` | - |
| GET | /api/time_slots/:id | - | `{ "id": 1, "financial_planner_id": 1, ... }` | 404 |
| DELETE | /api/time_slots/:id | - | `204 No Content` | 404, 409（予約済み） |

**ビジネスルール:**
- `destroy`アクション: `time_slot.reservation`が存在する場合、HTTP 409で削除を拒否

### 予約管理ドメイン

#### Reservation（モデル - 集約ルート）

**責任と境界**
- **主要責任:** ユーザーとFPの予約データの管理、`TimeSlot.reserved`状態の整合性保証（集約ルート）
- **ドメイン境界:** 予約管理サブドメイン
- **データ所有権:** 予約情報（`user_id`, `time_slot_id`の関連付け）、関連する`TimeSlot`の`reserved`状態
- **トランザクション境界:** 予約作成・削除時は`TimeSlot#reserved`更新を含む単一トランザクション

**依存関係**
- **インバウンド:** `UseCases::ApplicationServices::Reservations::CreateReservation`
- **アウトバウンド:** `User`（belongs_to関連）、`TimeSlot`（belongs_to関連）、`FinancialPlanner`（through time_slot）
- **外部:** なし

**契約定義**

**データモデル契約（集約ルート）:**
```ruby
# app/models/reservation.rb
class Reservation < ApplicationRecord
  belongs_to :user
  belongs_to :time_slot
  has_one :financial_planner, through: :time_slot

  validates :user_id, presence: true
  validates :time_slot_id, presence: true, uniqueness: true

  # 集約ルートとしての責任: TimeSlotの状態管理
  after_create :mark_time_slot_as_reserved
  after_destroy :mark_time_slot_as_available

  # 集約ルートとしてのファクトリーメソッド
  # @param user [User] 予約するユーザー
  # @param time_slot [TimeSlot] 予約枠
  # @return [Reservation] 作成された予約
  # @raise [TimeSlotAlreadyReservedError] 既に予約済みの枠
  def self.create_with_time_slot!(user:, time_slot:)
    raise TimeSlotAlreadyReservedError if time_slot.reserved?

    create!(user: user, time_slot: time_slot)
  end

  class TimeSlotAlreadyReservedError < StandardError; end

  private

  # 不変条件を維持: reserved = true ⇔ reservationが存在
  def mark_time_slot_as_reserved
    time_slot.update_column(:reserved, true)
  end

  def mark_time_slot_as_available
    time_slot.update_column(:reserved, false)
  end
end
```

**バリデーション:**
- `user_id`: 必須、外部キー制約
- `time_slot_id`: 必須、一意（1つの枠に1つの予約のみ）

**状態管理:**
- **状態:** Confirmed（本フェーズではキャンセル機能なし）
- **永続化:** `reservations`テーブル
- **同時実行:** `time_slot_id`のユニーク制約とトランザクションで競合を防止

**集約ルートとしての責任:**
- **不変条件の保証:** `TimeSlot.reserved = true` ⇔ 対応する`Reservation`が存在
- **ライフサイクル管理:** `after_create`/`after_destroy`で`TimeSlot.reserved`を自動更新
- **ファクトリーメソッド:** `create_with_time_slot!`で予約作成とバリデーションを集約

**統合戦略:**
- **変更アプローチ:** 新規テーブル・モデル追加（既存コード変更なし）
- **後方互換性:** 該当なし（新規機能）
- **移行パス:** Ridgepoleでスキーマ適用後、即座に利用可能

#### ReservationsController

**責任と境界**
- **主要責任:** 予約のHTTPリクエスト/レスポンス処理（ビジネスロジックはアプリケーションサービスに委譲）
- **ドメイン境界:** プレゼンテーション層
- **データ所有権:** なし（アプリケーションサービスに委譲）
- **トランザクション境界:** なし（アプリケーションサービス層で管理）

**依存関係**
- **インバウンド:** クライアントアプリケーション（HTTP経由）
- **アウトバウンド:** `UseCases::ApplicationServices::Reservations::CreateReservation`、`Reservation`モデル（読み取りのみ）
- **外部:** なし

**APIコントラクト:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/reservations | `{ "user_id": 1, "time_slot_id": 5 }` | `{ "id": 1, "user_id": 1, "time_slot_id": 5, "created_at": "..." }` | 404（枠不存在）, 409（予約済み）, 422 |
| GET | /api/reservations | クエリパラメータ: `user_id`, `financial_planner_id` | `[{ "id": 1, "user": {...}, "time_slot": {...}, "financial_planner": {...} }]` | - |
| GET | /api/reservations/:id | - | `{ "id": 1, "user": {...}, "time_slot": {...}, "financial_planner": {...} }` | 404 |

**アプリケーションサービス連携（create action）:**
```ruby
# app/controllers/api/reservations_controller.rb (create action)
def create
  service = UseCases::ApplicationServices::Reservations::CreateReservation.new
  reservation = service.call(user: current_user, time_slot_id: params[:time_slot_id])

  render json: reservation, status: :created
rescue UseCases::ApplicationServices::Reservations::CreateReservation::TimeSlotNotFoundError
  render json: { error: 'TimeSlot not found' }, status: :not_found
rescue UseCases::ApplicationServices::Reservations::CreateReservation::TimeSlotNotAvailableError
  render json: { error: 'TimeSlot already reserved' }, status: :conflict
rescue ActiveRecord::RecordInvalid => e
  render json: { errors: e.record.errors }, status: :unprocessable_entity
end
```

**責任の分離:**
- **HTTPレスポンス処理:** コントローラーの責任
- **トランザクション管理:** アプリケーションサービスの責任
- **ビジネスルール:** ドメインモデル（`Reservation`集約ルート）の責任

## データモデル

### 物理データモデル

本システムは以下の4つのテーブルで構成される。スキーマは`db/Schemafile`（Ridgepole）で管理する。

```mermaid
erDiagram
    users ||--o{ reservations : "has_many"
    financial_planners ||--o{ time_slots : "has_many"
    time_slots ||--o| reservations : "has_one"

    users {
        bigint id PK
        string name
        datetime created_at
        datetime updated_at
    }

    financial_planners {
        bigint id PK
        string name
        string specialty
        datetime created_at
        datetime updated_at
    }

    time_slots {
        bigint id PK
        bigint financial_planner_id FK
        datetime start_time
        boolean reserved
        datetime created_at
        datetime updated_at
    }

    reservations {
        bigint id PK
        bigint user_id FK
        bigint time_slot_id FK
        datetime created_at
        datetime updated_at
    }
```

#### usersテーブル

**目的:** 一般ユーザーの情報を保存

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | ユーザーID |
| name | string(255) | NOT NULL | ユーザー名 |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)

**Ridgepole定義:**
```ruby
create_table "users", force: :cascade do |t|
  t.string "name", null: false, limit: 255
  t.timestamps
end
```

#### financial_plannersテーブル

**目的:** ファイナンシャルプランナーの情報を保存

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | FP ID |
| name | string(255) | NOT NULL | FP名 |
| specialty | string(255) | NOT NULL | 専門分野（例: "資産運用", "保険相談"） |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)

**Ridgepole定義:**
```ruby
create_table "financial_planners", force: :cascade do |t|
  t.string "name", null: false, limit: 255
  t.string "specialty", null: false, limit: 255
  t.timestamps
end
```

#### time_slotsテーブル

**目的:** FPの予約可能な時間枠を保存

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | 時間枠ID |
| financial_planner_id | bigint | FK, NOT NULL | FP ID（外部キー） |
| start_time | datetime | NOT NULL | 開始時刻 |
| reserved | boolean | NOT NULL, DEFAULT false | 予約済みフラグ |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)
- UNIQUE INDEX (`financial_planner_id`, `start_time`) - 重複予約枠防止
- INDEX (`reserved`) - 利用可能枠検索用

**外部キー制約:**
- `financial_planner_id` → `financial_planners.id` (ON DELETE CASCADE)

**Ridgepole定義:**
```ruby
create_table "time_slots", force: :cascade do |t|
  t.bigint "financial_planner_id", null: false
  t.datetime "start_time", null: false
  t.boolean "reserved", default: false, null: false
  t.timestamps

  t.index ["financial_planner_id", "start_time"], unique: true, name: "index_time_slots_on_fp_and_start_time"
  t.index ["reserved"], name: "index_time_slots_on_reserved"
end

add_foreign_key "time_slots", "financial_planners", on_delete: :cascade
```

#### reservationsテーブル

**目的:** ユーザーとFPの予約情報を保存

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | 予約ID |
| user_id | bigint | FK, NOT NULL | ユーザーID（外部キー） |
| time_slot_id | bigint | FK, NOT NULL, UNIQUE | 時間枠ID（外部キー、一意） |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)
- UNIQUE INDEX (`time_slot_id`) - 1つの枠に1つの予約のみ
- INDEX (`user_id`) - ユーザーの予約検索用

**外部キー制約:**
- `user_id` → `users.id` (ON DELETE CASCADE)
- `time_slot_id` → `time_slots.id` (ON DELETE CASCADE)

**Ridgepole定義:**
```ruby
create_table "reservations", force: :cascade do |t|
  t.bigint "user_id", null: false
  t.bigint "time_slot_id", null: false
  t.timestamps

  t.index ["time_slot_id"], unique: true, name: "index_reservations_on_time_slot_id"
  t.index ["user_id"], name: "index_reservations_on_user_id"
end

add_foreign_key "reservations", "users", on_delete: :cascade
add_foreign_key "reservations", "time_slots", on_delete: :cascade
```

### ビジネスルールと不変条件

**集約とトランザクション境界:**
- **Userアグリゲート:** User + Reservations（予約削除時はユーザー削除と連動）
- **FinancialPlannerアグリゲート:** FinancialPlanner + TimeSlots + Reservations（FP削除時はすべて連動削除）
- **Reservationトランザクション:** Reservation作成 + TimeSlot.reserved更新（ACID保証）

**不変条件:**
1. `time_slots.reserved = true` ⇔ 対応する`reservation`レコードが存在
2. 1つの`time_slot`に対して最大1つの`reservation`のみ存在可能
3. `time_slots.start_time`は営業時間ルールに準拠（バリデーションで強制）
4. 同一FP・同一時刻の`time_slot`は1つのみ存在可能（ユニーク制約で強制）

## エラーハンドリング

### エラー戦略

本システムは、Rails標準のエラーハンドリング機構を活用し、3つのエラーカテゴリに対応する。

**設計原則:**
- HTTPステータスコードでエラー種別を明示
- JSON形式で構造化されたエラーメッセージを返す
- モデルバリデーションエラーはフィールドレベルで詳細を提供
- 内部エラーは詳細をログに記録、クライアントには簡潔なメッセージのみ返す

### エラーカテゴリと応答

#### ユーザーエラー（4xx）

**400 Bad Request:**
- **発生条件:** リクエストパラメータの形式が不正（例: JSON構文エラー）
- **応答例:**
```json
{
  "error": "Invalid JSON format"
}
```
- **クライアント対応:** リクエスト形式を修正して再送信

**401 Unauthorized:**
- **発生条件:** 認証が必要なエンドポイントに未認証でアクセス
- **応答例:**
```json
{
  "error": "Unauthorized"
}
```
- **クライアント対応:** ログインエンドポイント（`POST /api/login`）でセッション確立後に再試行

**404 Not Found:**
- **発生条件:** 指定されたリソースIDが存在しない
- **応答例:**
```json
{
  "error": "Resource not found"
}
```
- **クライアント対応:** 正しいリソースIDを使用、またはリソース一覧から選択

**409 Conflict:**
- **発生条件:** 既に予約済みの枠を予約しようとした、または予約済みの枠を削除しようとした
- **応答例:**
```json
{
  "error": "TimeSlot already reserved"
}
```
- **クライアント対応:** 別の利用可能な枠を選択、または現在の状態を再取得

**422 Unprocessable Entity:**
- **発生条件:** バリデーションエラー（営業時間外、必須フィールド欠如、重複など）
- **応答例:**
```json
{
  "errors": {
    "start_time": ["cannot be on Sunday", "must be at 00 or 30 minutes"],
    "name": ["can't be blank"]
  }
}
```
- **クライアント対応:** エラーメッセージに従ってフィールドを修正して再送信

#### システムエラー（5xx）

**500 Internal Server Error:**
- **発生条件:** アプリケーション内部エラー、予期しない例外
- **応答例:**
```json
{
  "error": "Internal server error"
}
```
- **ログ記録:** 完全なスタックトレースとリクエスト詳細をRailsログに記録
- **クライアント対応:** しばらく待ってから再試行、繰り返す場合はサポートに連絡

**503 Service Unavailable:**
- **発生条件:** データベース接続失敗、外部サービス停止
- **応答例:**
```json
{
  "error": "Service temporarily unavailable"
}
```
- **クライアント対応:** 指数バックオフで再試行

#### ビジネスロジックエラー（422）

営業時間外予約枠作成など、ビジネスルール違反は422で返す。

**応答例（営業時間外）:**
```json
{
  "errors": {
    "start_time": ["must be between 10:00 and 17:30 on weekdays"]
  }
}
```

**応答例（重複予約枠）:**
```json
{
  "errors": {
    "start_time": ["already exists for this financial planner"]
  }
}
```

### 監視とロギング

**エラートラッキング:**
- すべての5xxエラーはRailsログ（`log/production.log`）に記録
- 4xxエラーは簡潔にログ記録（デバッグ時のみ詳細）
- 将来的にSentry/Rollbar等の外部エラートラッキングサービスと統合可能

**ヘルスモニタリング:**
- `/up`エンドポイント（既存）でアプリケーション正常性を確認
- データベース接続チェックを含む
- ロードバランサー/監視ツールから定期的にポーリング

**ログ形式:**
```
[ERROR] 2025-11-08 21:00:00 +0900 ReservationsController#create
  ActiveRecord::RecordNotFound: Couldn't find TimeSlot with 'id'=999
  Request: POST /api/reservations {user_id: 1, time_slot_id: 999}
  Session: {user_id: 1}
```

## テスト戦略

本システムは、RSpec、FactoryBot、Shoulda Matchersを使用した3層のテスト戦略を採用する。

### モデルテスト（spec/models/）

**対象:** Active Recordモデルのバリデーション、アソシエーション、ビジネスロジック

**重要テストケース:**

1. **User（spec/models/user_spec.rb）:**
   - バリデーション: `name`が必須であることを検証（Shoulda Matchers使用）
   - アソシエーション: `has_many :reservations`を検証（Shoulda Matchers使用）

2. **FinancialPlanner（spec/models/financial_planner_spec.rb）:**
   - バリデーション: `name`, `specialty`が必須であることを検証
   - アソシエーション: `has_many :time_slots`, `has_many :reservations, through: :time_slots`を検証

3. **TimeSlot（spec/models/time_slot_spec.rb）:**
   - バリデーション: `start_time`が必須、FPごとに一意であることを検証
   - カスタムバリデーション: `TimeSlotValidator`による営業時間ルール検証
     - 日曜日の枠が拒否されることを検証
     - 平日10:00-17:30範囲外が拒否されることを検証
     - 土曜日11:00-14:30範囲外が拒否されることを検証
     - 30分刻み以外（例: 10:15）が拒否されることを検証
   - メソッド: `end_time`が正しく30分後を返すことを検証
   - スコープ: `available`が`reserved: false`の枠のみ返すことを検証

4. **Reservation（spec/models/reservation_spec.rb）:**
   - バリデーション: `user_id`, `time_slot_id`が必須、`time_slot_id`が一意であることを検証
   - カスタムバリデーション: 既に予約済みの枠に予約できないことを検証
   - アソシエーション: `belongs_to :user`, `belongs_to :time_slot`を検証

5. **TimeSlotValidator（spec/validators/time_slot_validator_spec.rb）:**
   - 各営業時間ルールを独立してテスト
   - 境界値テスト（9:30, 10:00, 17:30, 18:00など）

### コントローラテスト（spec/requests/）

**対象:** APIエンドポイントのHTTPレスポンス、ステータスコード、認証、エラーハンドリング

**重要テストケース:**

1. **UsersController（spec/requests/api/users_spec.rb）:**
   - `POST /api/users`: 有効なパラメータで201が返ること
   - `POST /api/users`: 無効なパラメータで422が返ること
   - `GET /api/users/:id`: 存在するユーザーで200が返ること
   - `GET /api/users/:id`: 存在しないIDで404が返ること

2. **FinancialPlannersController（spec/requests/api/financial_planners_spec.rb）:**
   - UsersControllerと同様のCRUDテスト

3. **TimeSlotsController（spec/requests/api/time_slots_spec.rb）:**
   - `POST /api/time_slots`: FP認証済みで有効な時刻の枠が作成できること（201）
   - `POST /api/time_slots`: 未認証で401が返ること
   - `POST /api/time_slots`: 日曜日の枠で422が返ること
   - `POST /api/time_slots`: 既存の枠と重複する時刻で422が返ること
   - `GET /api/time_slots`: クエリパラメータ（`financial_planner_id`, `reserved`）でフィルタリングできること
   - `DELETE /api/time_slots/:id`: 予約済みの枠で409が返ること
   - `DELETE /api/time_slots/:id`: 未予約の枠で204が返ること

4. **ReservationsController（spec/requests/api/reservations_spec.rb）:**
   - `POST /api/reservations`: ユーザー認証済みで利用可能な枠を予約できること（201）
   - `POST /api/reservations`: 未認証で401が返ること
   - `POST /api/reservations`: 既に予約済みの枠で409が返ること
   - `POST /api/reservations`: 存在しない枠IDで404が返ること
   - `POST /api/reservations`: 予約作成後、枠が`reserved: true`に更新されること
   - `GET /api/reservations`: `user_id`パラメータでユーザーの予約一覧が取得できること
   - `GET /api/reservations`: `financial_planner_id`パラメータでFPの予約一覧が取得できること

5. **ApplicationController（spec/requests/api/authentication_spec.rb）:**
   - `POST /api/login`: 有効なユーザーIDでログインできること（セッションにIDが保存されること）
   - `POST /api/login`: 有効なFP IDでログインできること
   - `DELETE /api/logout`: ログアウト後、セッションがクリアされること
   - 保護エンドポイント: 未認証で401が返ること

### 統合テスト（spec/requests/）

**対象:** 複数コンポーネントにまたがる重要なユーザーフロー

**重要テストケース:**

1. **予約作成フロー（spec/requests/api/reservation_flow_spec.rb）:**
   - ユーザーがログイン → FPの利用可能枠を検索 → 予約を作成 → 予約詳細を取得する一連のフローが成功すること
   - 予約作成後、同じ枠への再予約が409で失敗すること
   - FPがログイン → 自分の予約一覧を取得 → 予約が含まれることを確認

2. **予約枠ライフサイクル（spec/requests/api/time_slot_lifecycle_spec.rb）:**
   - FPがログイン → 予約枠を作成 → 枠の一覧に表示される → ユーザーが予約 → FPが予約済み枠の削除を試みて409で失敗

3. **同時予約競合テスト（spec/requests/api/concurrent_reservation_spec.rb）:**
   - 2つの並行リクエストが同じ枠を予約しようとした場合、1つのみ成功し、もう1つは409で失敗すること（トランザクション整合性の検証）

### テストデータ管理（FactoryBot）

**ファクトリ定義（spec/factories/）:**

```ruby
# spec/factories/users.rb
FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
  end
end

# spec/factories/financial_planners.rb
FactoryBot.define do
  factory :financial_planner do
    name { "#{Faker::Name.name} FP" }
    specialty { ["資産運用", "保険相談", "住宅ローン"].sample }
  end
end

# spec/factories/time_slots.rb
FactoryBot.define do
  factory :time_slot do
    association :financial_planner
    start_time { Time.zone.parse("2025-11-10 10:00:00") }  # 月曜10:00
    reserved { false }

    trait :reserved do
      reserved { true }
    end

    trait :saturday do
      start_time { Time.zone.parse("2025-11-15 11:00:00") }  # 土曜11:00
    end
  end
end

# spec/factories/reservations.rb
FactoryBot.define do
  factory :reservation do
    association :user
    association :time_slot
  end
end
```

### テストカバレッジ目標

- **モデル:** 100%（すべてのバリデーション、アソシエーション、メソッド）
- **コントローラー:** 90%以上（主要なハッピーパス、エラーケース）
- **統合テスト:** 主要ユーザーフロー3パターン以上

### CI/CD統合

**GitHub Actions（.github/workflows/ci.yml）:**
```yaml
- name: Run tests
  run: bundle exec rspec
- name: Run RuboCop
  run: bin/rubocop
- name: Run Brakeman
  run: bin/brakeman
```

すべてのプルリクエストで自動的にテストスイート、コード品質チェック、セキュリティスキャンを実行する。
