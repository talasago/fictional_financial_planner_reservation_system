# 技術設計書

## 概要

ファイナンシャルプランナー（FP）予約システムのバックエンドAPIを提供する。既存のRails 8.0.3 API専用アプリケーションに、ユーザー管理（role: customer/financial_planner）、予約枠管理、予約管理の3つのドメインを追加する。

**影響：** 3つのモデル（User, TimeSlot, Reservation）、4つのコントローラー、JWT認証、アプリケーションサービス層を追加

### 目標

- JWT認証による簡易ログイン（パスワードレス）
- 営業時間ルールに準拠した予約枠管理
- 悲観的ロックによる予約競合防止
- クリーンアーキテクチャのエッセンス適用

### 非目標

- パスワードベース認証
- 予約のキャンセル・変更機能
- 通知機能
- ユーザー情報更新機能

## アーキテクチャ

### 高レベルアーキテクチャ

```mermaid
graph TB
    Client[クライアント<br/>Web/Mobile App]

    subgraph "Rails API Application"
        Routes[ルーター<br/>/api/*]

        subgraph "Presentation Layer"
            AC[ApplicationController<br/>HTTP処理]
            UC[UsersController]
            TSC[TimeSlotsController]
            RC[ReservationsController]

            subgraph "Concerns (横断的関心事)"
                AuthConcern[Authenticatable<br/>認証・認可]
            end
        end

        subgraph "Application Layer"
            subgraph "Application Services"
                AS_CR[CreateReservation<br/>ApplicationService]
            end
        end

        subgraph "Infrastructure Layer"
            JwtDec[JwtDecoder<br/>JWT検証]
        end

        subgraph "Domain Layer"
            subgraph "Value Objects"
                BH[BusinessHours]
            end

            subgraph "Aggregates & Entities"
                U[User<br/>role: customer/financial_planner]
                TS[TimeSlot<br/>営業時間バリデーション含む]
                R[Reservation<br/>集約ルート]
            end
        end
    end

    DB[(MySQL<br/>Ridgepole管理)]

    Client --> Routes
    Routes --> AC
    AC --> AuthConcern
    AuthConcern --> JwtDec
    AuthConcern --> U

    AC --> UC
    AC --> TSC
    AC --> RC

    RC --> AS_CR
    AS_CR --> R

    UC --> U
    TSC --> TS

    TS --> BH
    R --> TS
    R --> U
    TS --> U

    U --> DB
    TS --> DB
    R --> DB
```

### 既存構成

- Rails 8.0.3 API専用モード
- MySQL 8+ with Ridgepole
- `/api`名前空間のRESTful API
- RSpec + FactoryBot + Shoulda Matchers

### 新規追加コンポーネント

**ドメイン層（Domain Layer）：**
- `User`モデル（role: customer/financial_planner）
- `TimeSlot`モデル（FPの予約枠、営業時間バリデーション含む）
- `Reservation`モデル（集約ルート）
- `Domain::ValueObjects::BusinessHours`（営業時間判定ロジック）

**アプリケーション層（Application Layer）：**
- `UseCases::ApplicationServices::Reservations::CreateReservation`（予約作成サービス）

**インフラ層（Infrastructure Layer）：**
- `Infrastructure::JwtDecoder`（JWT検証）

**プレゼンテーション層（Presentation Layer）：**
- `Authenticatable` Concern（認証・認可）
- `Api::UsersController`（ユーザー登録・プロフィール）
- `Api::SessionsController`（ログイン・ログアウト）
- `Api::TimeSlotsController`（予約枠CRUD）
- `Api::ReservationsController`（予約CRUD）

### レイヤー構成

```
app/
├── controllers/                    # プレゼンテーション層
│   ├── concerns/
│   │   └── authenticatable.rb
│   └── api/
│       ├── users_controller.rb
│       ├── sessions_controller.rb
│       ├── time_slots_controller.rb
│       └── reservations_controller.rb
├── use_cases/                      # アプリケーション層
│   └── application_services/
│       └── reservations/
│           └── create_reservation.rb
├── infrastructure/                 # インフラ層
│   └── jwt_decoder.rb
├── domain/                         # ドメイン層
│   └── value_objects/
│       └── business_hours.rb
└── models/                         # ドメイン層（集約ルート、エンティティ）
    ├── user.rb
    ├── time_slot.rb
    └── reservation.rb
```

**各層の責任：**

| 層 | 責任 |
|----|------|
| プレゼンテーション層 | HTTPリクエスト/レスポンス処理、JSON変換 |
| アプリケーション層 | ユースケース調整、トランザクション管理 |
| ドメイン層 | ビジネスルール、不変条件の保証 |
| インフラ層 | 外部ライブラリ、技術的実装詳細 |

**注：** ActiveRecordモデルをドメインモデルとして活用（リポジトリパターンは非適用）

## 主要設計決定

### 決定1: JWTトークンベース認証

`jwt` gemを使用し、`Authenticatable` Concern内でJWT生成・検証を実装。

**実装：**
- ログイン時にuser_idをペイロードとするJWTを返却
- 以降のリクエストで`Authorization: Bearer <token>`ヘッダーで認証
- `Infrastructure::JwtDecoder`でトークン検証
- `current_user`ヘルパーでユーザー取得

**理由：** ステートレス、CORS問題なし、SPA対応が容易

### 決定2: バリューオブジェクトによる営業時間検証

`TimeSlot`モデル内で`validate`メソッドを使用し、営業時間ルール（平日10:00-17:30、土曜11:00-14:30、30分刻み）と未来日付チェックを検証。

**実装：**
- `TimeSlot`モデル内で以下のバリデーションを定義：
  - `validate :start_time_must_be_future` - 未来日付検証
  - `validate :start_time_must_be_valid_business_hours` - 営業時間検証
- `Domain::ValueObjects::BusinessHours`にすべての判定ロジックを委譲

**理由：**
- 複雑なビジネスルールは`BusinessHours`バリューオブジェクトで一元管理
- 未来日付チェックは営業時間チェックより前に実行する（早期リターン）
- `TimeSlot`でのみ使用されるため、カスタムバリデータクラスは不要
- Railsの標準的なバリデーションパターンに従い、シンプルさを保つ

### 決定3: 悲観的ロックによる予約競合防止

`time_slots.reserved`フラグ + 悲観的ロック（`SELECT FOR UPDATE`）で重複予約を防止。

**実装：**
```ruby
ActiveRecord::Base.transaction do
  time_slot = TimeSlot.lock.find(params[:time_slot_id])
  raise ConflictError if time_slot.reserved?

  reservation = Reservation.create!(user: current_user, time_slot: time_slot)
  time_slot.update!(reserved: true)
end
```

**理由：** 同時リクエストによる重複予約を確実に防止、MySQLのInnoDB行ロックを活用

### 決定4: バリューオブジェクトによる営業時間カプセル化

`Domain::ValueObjects::BusinessHours`で営業時間判定ロジックを集約。

**実装：**
- `business_day?(time)`: 営業日判定
- `valid_time?(time)`: 営業時間・30分刻み検証
- 不変オブジェクト、スレッドセーフ

**理由：** ビジネスルールの一元管理、再利用性、DDDパターン適用練習

### 決定5: 明示的メソッドによる不変条件保証

`Reservation`モデルに明示的ファクトリーメソッドを実装し、`TimeSlot.reserved`状態の整合性を保証。

**実装：**
- `Reservation.create_with_time_slot!(user, time_slot)`: 予約作成 + reserved更新
- `Reservation#destroy_and_release_slot!`: 予約削除 + 枠解放
- コールバックは使用せず、明示的に呼び出し

**理由：** コールバック地獄の回避、明示性、テスト容易性

### 決定6: アプリケーションサービスによるユースケース調整

`UseCases::ApplicationServices::Reservations::CreateReservation`で予約作成ユースケースをカプセル化。

**実装：**
- コントローラーはHTTP処理のみ
- アプリケーションサービスがトランザクション管理とビジネスロジック調整
- `call(user, time_slot_id)`メソッドで実行

**適用範囲：** `ReservationsController#create`のみ（複雑なトランザクション + 状態遷移）

**理由：** 責任の分離、テスト容易性、クリーンアーキテクチャ準拠（練習として）

## データモデル

### usersテーブル

| カラム | 型 | 制約 | 説明 |
|--------|-----|------|------|
| id | bigint | PK | ユーザーID |
| name | string | NOT NULL | ユーザー名またはFP名 |
| role | enum | NOT NULL, DEFAULT 'customer' | 'customer'または'financial_planner' |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

### time_slotsテーブル

| カラム | 型 | 制約 | 説明 |
|--------|-----|------|------|
| id | bigint | PK | 予約枠ID |
| financial_planner_id | bigint | NOT NULL, FK → users.id | FP（外部キー） |
| start_time | datetime | NOT NULL | 開始時刻（30分単位） |
| reserved | boolean | NOT NULL, DEFAULT false | 予約済みフラグ |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス：**
- UNIQUE (financial_planner_id, start_time) - 重複防止

**外部キー：**
- financial_planner_id → users.id (ON DELETE CASCADE)

### reservationsテーブル

| カラム | 型 | 制約 | 説明 |
|--------|-----|------|------|
| id | bigint | PK | 予約ID |
| user_id | bigint | NOT NULL, FK → users.id | ユーザー（外部キー） |
| time_slot_id | bigint | NOT NULL, UNIQUE, FK → time_slots.id | 予約枠（外部キー） |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス：**
- UNIQUE (time_slot_id) - 1枠1予約

**外部キー：**
- user_id → users.id (ON DELETE CASCADE)
- time_slot_id → time_slots.id (ON DELETE RESTRICT)

### ビジネスルール

1. **営業時間：** 平日10:00-17:30、土曜11:00-14:30、日曜休業、30分刻み
2. **未来日付：** 予約枠の開始時刻は現在時刻より未来である必要がある
3. **予約枠の一意性：** 同じFPの同じ時刻に複数の枠は不可
4. **予約の排他性：** 1つの枠に1つの予約のみ
5. **状態整合性：** `reserved: true` ⇔ `reservation`が存在
6. **削除制約：** 予約済みの枠は削除不可

## コンポーネントとインターフェース

### Domain::ValueObjects::BusinessHours

**責務：** 営業時間ルールの判定ロジック

**インターフェース：**

```ruby
module Domain
  module ValueObjects
    class BusinessHours
      # 営業日判定
      def self.business_day?(time)
        # 日曜日 → false、平日・土曜 → true
      end

      # 営業時間・30分刻み検証
      def self.valid_time?(time)
        # 平日10:00-17:30、土曜11:00-14:30、30分刻み
      end

      # 未来日付検証
      def self.future?(time)
        # 現在時刻より未来かを判定
      end

      # バリデーションエラーメッセージ生成
      def self.build_invalid_time_message(time)
        # 営業時間外またはフォーマットエラーメッセージを生成
      end

      def self.build_past_time_message
        # 過去日付エラーメッセージを生成
      end
    end
  end
end
```

### Infrastructure::JwtDecoder

**責務：** JWTトークンの検証とペイロード抽出

**インターフェース：**
```ruby
module Infrastructure
  class JwtDecoder
    def self.decode(token)
      # トークン検証、ペイロード返却
      # 失敗時は例外
    end
  end
end
```

### Authenticatable Concern

**責務：** 認証・認可

**インターフェース：**
```ruby
module Authenticatable
  extend ActiveSupport::Concern

  class AuthenticationError < StandardError; end

  included do
    rescue_from AuthenticationError do |e|
      render json: { error: e.message }, status: :unauthorized
    end
  end

  attr_reader :current_user

  def authenticate_request!

  # FP権限チェック
  def authorize_financial_planner!
    raise AuthenticationError unless current_user&.financial_planner?
  end
end
```

### UseCases::ApplicationServices::Reservations::CreateReservation

**責務：** 予約作成ユースケースの調整

**インターフェース：**
```ruby
module UseCases
  module ApplicationServices
    module Reservations
      class CreateReservation
        def self.call(user, time_slot_id)
          ActiveRecord::Base.transaction do
            time_slot = TimeSlot.lock.find(time_slot_id)
            Reservation.create_with_time_slot!(user, time_slot)
          end
        end
      end
    end
  end
end
```

### Reservationモデル（集約ルート）

**責務：** 予約ドメインロジック、不変条件の保証

**インターフェース：**
```ruby
class Reservation < ApplicationRecord
  belongs_to :user
  belongs_to :time_slot

  validates :user, :time_slot, presence: true
  validate :time_slot_must_be_available

  # 明示的ファクトリーメソッド
  def self.create_with_time_slot!(user, time_slot)
    raise TimeSlotNotAvailableError if time_slot.reserved?

    reservation = create!(user: user, time_slot: time_slot)
    time_slot.update!(reserved: true)
    reservation
  end

  # 明示的削除メソッド
  def destroy_and_release_slot!
    transaction do
      time_slot.update!(reserved: false)
      destroy!
    end
  end
end
```

## APIエンドポイント

### ユーザー管理

```
POST   /api/users              # ユーザー登録
POST   /api/sessions           # ログイン（JWT返却）
DELETE /api/sessions           # ログアウト
GET    /api/users/me           # 現在のユーザー情報
```

### 予約枠管理（FPのみ）

```
POST   /api/time_slots         # 予約枠作成
GET    /api/time_slots         # 自分の予約枠一覧
DELETE /api/time_slots/:id     # 予約枠削除
```

### 予約管理

```
POST   /api/reservations                              # 予約作成
GET    /api/reservations                              # 自分の予約一覧
GET    /api/reservations/:id                          # 予約詳細
GET    /api/financial_planners/:fp_id/available_slots # FPの空き枠一覧
```

## エラーハンドリング

| HTTPステータス | 用途 |
|---------------|------|
| 200 OK | 正常取得 |
| 201 Created | 正常作成 |
| 204 No Content | 正常削除 |
| 401 Unauthorized | 認証エラー |
| 404 Not Found | リソース不存在 |
| 409 Conflict | 競合エラー（予約済み枠の予約試行） |
| 422 Unprocessable Entity | バリデーションエラー |
| 500 Internal Server Error | サーバーエラー |

## テスト戦略

### モデルテスト（spec/models/）

**User：**
- バリデーション（name必須）
- メソッド（`customer?`, `financial_planner?`）

**TimeSlot：**
- バリデーション（start_time必須、未来日付、営業時間、重複なし）
- 未来日付検証（過去日付の場合はエラー）
- 営業時間検証（平日10:00-17:30、土曜11:00-14:30、30分刻み）

**Reservation：**
- バリデーション（user, time_slot必須、予約枠未予約）
- `create_with_time_slot!`メソッド（reserved更新確認）
- `destroy_and_release_slot!`メソッド（枠解放確認）

### アプリケーションサービステスト（spec/use_cases/）

**CreateReservation：**
- 正常系（予約作成 + reserved更新）
- 異常系（予約済み枠、存在しない枠）
- トランザクション確認（ロールバック）

### インフラテスト（spec/infrastructure/）

**JwtDecoder：**
- 正常なトークンのデコード
- 無効なトークン、期限切れトークンの処理

### バリューオブジェクトテスト（spec/domain/value_objects/）

**BusinessHours：**
- 営業日判定（平日true、土曜true、日曜false）
- 営業時間判定（平日10:00-17:30、土曜11:00-14:30）
- 30分刻み検証
- 未来日付判定（過去の日時でfalse、未来の日時でtrue）

### コントローラーテスト（spec/requests/）

- 認証・認可テスト
- HTTPステータスコード確認
- JSONレスポンス形式確認

### 統合テスト

- 予約作成フロー（ログイン → 空き枠検索 → 予約作成）
- 悲観的ロックテスト（同時リクエスト）

### FactoryBot

```ruby
# spec/factories/users.rb
FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
    role { :customer }

    trait :financial_planner do
      role { :financial_planner }
    end
  end
end

# spec/factories/time_slots.rb
FactoryBot.define do
  factory :time_slot do
    association :financial_planner, factory: [:user, :financial_planner]
    start_time { 1.week.from_now.change(hour: 10, min: 0) }
    reserved { false }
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

## 型チェック（RBS + Steep）

### 型定義配置

```
sig/
├── models/
│   ├── user.rbs
│   ├── time_slot.rbs
│   └── reservation.rbs
├── controllers/
│   └── api/
│       ├── users_controller.rbs
│       ├── sessions_controller.rbs
│       ├── time_slots_controller.rbs
│       └── reservations_controller.rbs
├── use_cases/
│   └── application_services/
│       └── reservations/
│           └── create_reservation.rbs
├── infrastructure/
│   └── jwt_decoder.rbs
└── domain/
    └── value_objects/
        └── business_hours.rbs
```

### 型チェック実行

```bash
docker exec $CONTAINER bin/typecheck
```

## 実装順序

実装は3つのフェーズに分けて段階的に進めます。詳細なタスクは`tasks.md`を参照してください。

### フェーズ1: 基盤となる認証とユーザー管理機能
1. usersテーブル作成
2. Userモデル実装（role enum）
3. JWT認証インフラ構築（JwtDecoder、Authenticatable Concern）
4. ユーザー登録・ログイン・プロフィールAPI実装

### フェーズ2: 予約枠管理機能
1. time_slotsテーブル作成
2. 営業時間ロジック実装（BusinessHours、TimeSlotValidator）
3. TimeSlotモデル実装
4. 予約枠CRUD API実装（FP権限）

### フェーズ3: 予約管理機能
1. reservationsテーブル作成
2. Reservationモデル実装（不変条件保証メソッド）
3. CreateReservationアプリケーションサービス実装（悲観的ロック）
4. 予約CRUD API実装

**補足：** 各フェーズでRBS型定義と単体/統合テストを並行実施

## 技術スタック

- **Ruby:** 3.4.6
- **Rails:** 8.0.3（API専用）
- **データベース:** MySQL 8+（Ridgepole管理）
- **認証:** `jwt` gem
- **テスト:** RSpec + FactoryBot + Shoulda Matchers
- **型チェック:** RBS + Steep
