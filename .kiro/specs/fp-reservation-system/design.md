# 技術設計書

## 概要

本機能は、ファイナンシャルプランナー（FP）予約システムのバックエンドAPIを提供する。既存のRails 8.0.3 API専用アプリケーションに対し、ユーザー管理（roleベース：顧客・FP）、予約枠管理、予約管理の3つの主要ドメインを追加する。

**目的:** ユーザーとファイナンシャルプランナー間の相談予約を管理するRESTful APIを提供し、シームレスな予約体験を実現する。

**ユーザー:**
- 一般ユーザー: FPとの相談予約を検索・作成・閲覧する
- ファイナンシャルプランナー: 予約枠を管理し、予約を確認する
- フロントエンドアプリケーション開発者: APIを利用してWebやモバイルアプリケーションを構築する

**影響:** 現在の空のAPIアプリケーション（`/api`名前空間のみ定義済み）に対し、3つの新規ドメインモデル（User, TimeSlot, Reservation）、8つのAPIエンドポイント、JWT認証機構を追加する。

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
- FPの専門分野（specialty）管理（将来的な拡張として検討）
- ユーザー情報の更新機能（`PUT /api/users/:id`エンドポイント）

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
- 3つのドメインモデル: `User`（roleベース：customer/financial_planner）, `TimeSlot`, `Reservation`
- 3つのAPIコントローラー: `UsersController`, `TimeSlotsController`, `ReservationsController`
- 認証機能: JWTトークンベース認証（プレゼンテーション層の横断的関心事 + インフラ層のJWT検証）
- 認可機能: roleベース認可メソッド（`authorize_financial_planner!`）
- バリデーション: モデルレイヤーでのビジネスルール実装
- カスタムバリデーター: 営業時間検証用（`TimeSlotValidator`、`app/models/validators/`配下）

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
                TS[TimeSlot]
                R[Reservation<br/>集約ルート]
            end

            subgraph "Validators (models/validators)"
                TSV[TimeSlotValidator]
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

    TSV --> BH
    TS --> TSV
    R --> TS
    R --> U
    TS --> U

    U --> DB
    TS --> DB
    R --> DB
```

**アーキテクチャ統合:**
- **保持される既存パターン:** API専用モード、Ridgepoleスキーマ管理、RSpecテスト構成、`/api`名前空間
- **新規コンポーネントの根拠:**
  - 3つのドメインモデルは要件の主要エンティティに対応（Userはroleで顧客・FPを統合）
  - カスタムバリデーターは複雑な営業時間ルールをカプセル化
  - JWTトークンベース認証でRESTful API原則（ステートレス）に準拠、モバイル・クロスオリジン対応を実現
  - roleベース認可でシンプルなアクセス制御を実装
- **技術スタック整合性:** Ruby 3.4.6、Rails 8.0.3、MySQL 8+、RSpec、FactoryBot、Shoulda Matchers、RBS、Steepという確立されたスタックを踏襲（JWTライブラリのみ追加）
- **ステアリング準拠:** `structure.md`, `tech.md`, `product.md`で定義されたRails API専用設計、Ridgepole管理、RESTful設計原則に完全準拠

## 技術スタック整合性

本機能は既存の技術スタックに完全に準拠し、新規依存関係を導入しない。

**既存スタックとの整合性:**
- **Ruby 3.4.6 & Rails 8.0.3:** 標準的なActive RecordモデルとAction Controllerを使用
- **MySQL 8+ with Ridgepole:** `db/Schemafile`への宣言的スキーマ定義を追加
- **RSpec & FactoryBot & Shoulda Matchers:** 既存のテストインフラを拡張
- **RBS & Steep:** 静的型チェックによる品質保証を実装
- **Puma Webサーバー:** 設定変更なし
- **Solid Cache/Queue/Cable:** 本フェーズでは未使用、将来的な通知機能実装時に活用

**新規導入ライブラリ:**
- **jwt:** JSON Web Token認証の実装に使用（ステートレス認証、トークン生成・検証）

### 主要設計決定

#### 決定1: JWTトークンベース認証（パスワードレス）

**決定:** JWT（JSON Web Token）によるパスワードレス認証を実装

**コンテキスト:** 要件1.3「ユーザーIDでログイン、パスワード不要」という簡易認証要求に対応しつつ、API専用アプリケーションとして、クロスオリジン対応、ステートレス設計が必要

**代替案:**
1. **JWT（選択）:** ステートレス、REST原則準拠、クロスオリジン・モバイル対応が容易
2. **セッションベース（Cookie）:** Rails標準だがCORS・SameSite Cookie問題、ステートフル
3. **OAuth2/OpenID Connect:** 外部認証プロバイダー、本要件にはオーバースペック

**選択アプローチ:**
`jwt` gemを使用し、`ApplicationController`に`Authorization`ヘッダーベースの認証機構を実装。ログイン時にユーザーIDをペイロードに含むJWTトークンを生成・返却し、クライアントは以降のリクエストで`Authorization: Bearer <token>`ヘッダーで送信する。

**根拠:**
- RESTful API設計原則（ステートレス）に完全準拠
- CORS問題なし（ヘッダーベース）
- 水平スケーリングが容易（セッションストア不要）
- SPA（React/Vue等）との統合が標準的
- トークン有効期限による自動セッション管理

**トレードオフ:**
- **獲得:** スケーラビリティ、クロスオリジン対応、モバイル対応、REST原則準拠、ステートレス設計
- **犠牲:** 最小限の外部依存（`jwt` gem）の追加、トークン失効管理の実装複雑性（本フェーズでは対象外）

#### 決定2: カスタムバリデーターによる営業時間ルール実装

**決定:** `TimeSlotValidator`クラスを実装し、ActiveModelバリデーションとして営業時間ルールを検証

**コンテキスト:** 要件2.2〜2.5で定義された複雑な営業時間ルール（平日10:00-18:00、土曜11:00-15:00、日曜休業、30分刻み）を強制する必要がある

**代替案:**
1. **モデル内バリデーション:** `TimeSlot`モデルに直接記述、テスト困難、再利用不可
2. **サービスオブジェクト:** ビジネスロジック分離、本要件には過剰
3. **カスタムバリデーター（選択）:** ActiveModel統合、テスト容易、再利用可能

**選択アプローチ:**
`app/models/validators/time_slot_validator.rb`を作成し、`ActiveModel::Validator`を継承。曜日判定、時間範囲チェック、30分間隔検証ロジックをカプセル化。

**根拠:**
- ActiveModelとの自然な統合
- 単体テストが容易（モデルから独立）
- 将来的な営業時間ルール変更に対する柔軟性
- Railsの規約に準拠

**トレードオフ:**
- **獲得:** テスト容易性、保守性、再利用性、関心の分離
- **犠牲:** クラス数の増加（軽微）

#### 決定3: 悲観的ロックによる予約競合防止

**決定:** `time_slots`テーブルに`reserved`ブール値カラムを追加し、悲観的ロック（`SELECT FOR UPDATE`）とトランザクションで予約競合を確実に防止

**コンテキスト:** 要件3.3「既に予約済みの枠を予約しようとした場合、HTTP 409で拒否」という同時実行制御要求に対応。同時リクエストによる重複予約を完全に防止する必要がある

**代替案:**
1. **楽観的ロック（`lock_version`）:** Active Record標準、競合検出が遅延、UX影響大
2. **悲観的ロック（選択）:** `SELECT FOR UPDATE`で確実な排他制御、同時実行制御が確実
3. **データベース制約のみ:** Check-then-actパターンでは競合発生、不十分

**選択アプローチ:**
1. `time_slots.reserved`カラム（デフォルト`false`）を追加
2. `Reservation`作成時にトランザクション内で以下を実行：
   - `TimeSlot.lock.find(id)` で悲観的ロック取得
   - ロック取得後に `reserved?` をチェック
   - `reserved: false` の場合のみ予約作成と `reserved: true` 更新
3. `time_slot_id`のユニーク制約で二重保護

**根拠:**
- 悲観的ロックにより、同時リクエストが確実に直列化される
- Check-then-actの競合条件（race condition）を完全に排除
- MySQLのInnoDB行ロック機構を活用
- デッドロックリスクは低い（予約枠単位のロック、ロック保持時間が短い）
- データ整合性がアプリケーション層とデータベース層の両方で保証

**トレードオフ:**
- **獲得:** データ整合性の確実性、同時実行制御の正確性、競合条件の完全排除
- **犠牲:** 楽観的ロックと比較して若干のパフォーマンス低下（本要件では許容範囲）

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

#### 決定5: 明示的メソッドによる不変条件の保証（中間アプローチ）

**決定:** `Reservation`モデルに明示的なファクトリーメソッド・削除メソッドを実装し、`TimeSlot.reserved`状態の整合性をドメインモデル層で保証（コールバックは使用しない）

**コンテキスト:** 「`reserved: true` ⇔ `reservation`が存在」という不変条件の維持が必要だが、ActiveRecordコールバックに依存するとコールバック地獄に陥るリスクがある

**代替案:**
1. **コントローラー層で管理:** シンプルだが整合性保証が弱い、コードの重複
2. **コールバック（after_create/after_destroy）:** 自動的だがコールバック地獄のリスク、テストが複雑
3. **明示的メソッド（選択）:** 明示的で理解しやすい、コールバック地獄を回避

**選択アプローチ:**
1. `Reservation`に`create_with_time_slot!`クラスメソッドを追加し、予約作成 + `reserved`更新をトランザクション内で明示的に実行
2. `Reservation`に`destroy_and_release_slot!`インスタンスメソッドを追加し、予約削除 + 枠解放をトランザクション内で明示的に実行
3. `after_create`/`after_destroy`コールバックは使用せず、呼び出し側が明示的にメソッドを選択

**根拠:**
- データ整合性の保証がドメインモデル層に移動し、コントローラーがシンプルに
- コールバック地獄を回避し、明示的でテストしやすい
- 何が起こっているか一目瞭然（`destroy_and_release_slot!`を呼べば枠が解放されることが明確）
- 柔軟性が高い（通常の`destroy`も使える、必要に応じて選択可能）

**トレードオフ:**
- **獲得:** 明示性、コールバック地獄の回避、テスト容易性、柔軟性
- **犠牲:** 呼び出し側が正しいメソッドを選択する責任（ドキュメント・レビューでカバー）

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

**適用範囲:**

アプリケーションサービスは、以下の条件を**2つ以上**満たすユースケースにのみ適用する：

1. 複数モデルの協調更新が必要
2. 明示的なトランザクション管理が必要
3. 複雑なビジネスルール（バリデーション以外）が存在
4. 状態遷移ロジックが存在
5. 非HTTP経由での再利用が想定される

**適用対象:**
- ✅ `ReservationsController#create`（条件1,2,3,4,5をすべて満たす）
  - 複雑なトランザクション（悲観的ロック + TimeSlot.reserved更新）
  - ビジネスルール（予約可否判定、状態遷移）
- ❌ `UsersController`（条件を満たさない - シンプルなCRUD）
- ❌ `TimeSlotsController`（条件を満たさない - バリデーションはモデル層で処理）

**将来的な拡張:**
- ユーザー登録時に通知送信が必要になった場合 → `UseCases::ApplicationServices::Users::RegisterUser`を導入
- 予約枠削除時に複雑なキャンセルロジックが必要になった場合 → `UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot`を導入

これにより、「今は不要だが、必要になった時点で導入可能」という柔軟性を保証する。

### クリーンアーキテクチャとDDDのエッセンス適用

本設計は、Railsの規約を尊重しつつ、クリーンアーキテクチャとDDDのエッセンスを適用する。

**レイヤー構成:**

```
app/
├── controllers/                    # プレゼンテーション層（HTTP）
│   └── api/
│       ├── users_controller.rb
│       ├── sessions_controller.rb
│       ├── time_slots_controller.rb
│       └── reservations_controller.rb
├── use_cases/                      # アプリケーション層
│   ├── concerns/                   # 横断的関心事
│   │   └── authenticate.rb 
│   └── application_services/       # ビジネスユースケース
│       └── create_reservation.rb
├── infrastructure/                 # インフラ層
│   └── jwt_decoder.rb              # JWT検証（ドメイン非依存）
├── domain/                         # ドメイン層
│   └── value_objects/
│       └── business_hours.rb
└── models/                         # ドメイン層（集約ルート、エンティティ、バリデーション）
    ├── reservation.rb              # 集約ルート
    ├── time_slot.rb
    ├── user.rb
    └── validators/                 # バリデーション
        └── time_slot_validator.rb
```

**各層の責任:**

| 層 | 責任 | 例 |
|----|------|-----|
| **プレゼンテーション層** | HTTPリクエスト/レスポンス処理、JSON変換、HTTPヘッダー抽出 | `Api::ReservationsController`、`ApplicationController` |
| **アプリケーション層** | ユースケースの調整、トランザクション管理、例外変換 | `UseCases::ApplicationServices::Reservations::CreateReservation` |
| **ドメイン層** | ビジネスルール、不変条件の保証、ドメイン知識のカプセル化、role判定 | `Reservation`（集約ルート）、`Domain::ValueObjects::BusinessHours`<br>`User#financial_planner?` |
| **インフラ層** | 技術的実装詳細、外部ライブラリ、ドメイン非依存の技術サービス | `Infrastructure::JwtDecoder` |

**ActiveRecordの扱い:**

本設計では、Railsの規約を尊重し、**ActiveRecordモデルをドメインモデルとして活用**する。インフラ層（リポジトリパターン）は分離せず、ActiveRecordがドメインロジックとデータアクセスを兼ねる。

**理由:**
- Railsの規約から大きく逸脱しない
- チームの学習コストを抑える
- 現時点でデータアクセス層を交換する要件がない
- ActiveRecordを活用しつつ、十分にビジネスロジックをカプセル化可能

**DDD適用範囲:**
- **適用:** バリューオブジェクト、集約ルート
- **部分適用:** エンティティ（ActiveRecordと統合）
- **非適用:** リポジトリパターン（ActiveRecordを活用）

## システムフロー

### 予約作成フロー

```mermaid
sequenceDiagram
    participant C as クライアント
    participant RC as ReservationsController
    participant Auth as Authenticatable<br/>Concern
    participant AS as CreateReservation<br/>ApplicationService
    participant R as Reservation<br/>集約ルート
    participant TS as TimeSlot
    participant DB as データベース

    C->>RC: POST /api/reservations<br/>{user_id, time_slot_id}
    RC->>Auth: authenticate_request!

    alt 認証失敗
        Auth-->>RC: raise AuthenticationError
        RC-->>C: 401 Unauthorized
    end

    Auth-->>RC: @current_user設定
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
    Start([POST /api/time_slots]) --> Auth[authenticate_request!]
    Auth -->|認証失敗| Unauth[401 Unauthorized<br/>AuthenticationError]
    Auth -->|認証成功| FPCheck[authorize_financial_planner!]
    FPCheck -->|FP権限なし| Forbidden[401 Unauthorized<br/>AuthenticationError]
    FPCheck -->|FP権限あり| Parse[パラメータ解析<br/>start_time, fp_id]

    Parse --> CreateTS[TimeSlot.new<br/>start_time, fp_id]
    CreateTS --> Validate[TimeSlotValidator<br/>実行]

    Validate --> CheckDay{曜日判定}
    CheckDay -->|日曜日| RejectSunday[バリデーションエラー<br/>日曜日は営業していません]
    CheckDay -->|平日| CheckWeekdayTime{時刻チェック<br/>10:00-17:30?}
    CheckDay -->|土曜日| CheckSaturdayTime{時刻チェック<br/>11:00-14:30?}

    CheckWeekdayTime -->|No| RejectTime[バリデーションエラー<br/>営業時間外]
    CheckWeekdayTime -->|Yes| CheckInterval{30分刻み<br/>00分/30分?}
    CheckSaturdayTime -->|No| RejectTime
    CheckSaturdayTime -->|Yes| CheckInterval

    CheckInterval -->|No| RejectInterval[バリデーションエラー<br/>無効な時刻間隔]
    CheckInterval -->|Yes| CheckDuplicate{重複チェック<br/>同一FP・時刻?}

    CheckDuplicate -->|重複あり| Conflict[409 Conflict<br/>予約枠が重複しています]
    CheckDuplicate -->|なし| Save[DB保存<br/>time_slots INSERT]

    Save --> Success[201 Created<br/>予約枠レスポンス]

    RejectSunday --> ValidationError[422 Unprocessable Entity<br/>バリデーションエラー]
    RejectTime --> ValidationError
    RejectInterval --> ValidationError
    Unauth --> End([終了])
    Forbidden --> End
    Conflict --> End
    ValidationError --> End
    Success --> End
```

## 要件トレーサビリティ

| 要件 | 要件概要 | コンポーネント | インターフェース | フロー |
|------|---------|--------------|----------------|--------|
| 1.1 | ユーザー登録 | `User`, `UsersController` | `POST /api/users` | - |
| 1.2 | FP登録 | `User`, `UsersController` | `POST /api/users` | - |
| 1.3 | ログイン | `SessionsController#create` | `POST /api/login` | - |
| 1.4 | ログアウト | `SessionsController#destroy` | `DELETE /api/logout` | - |
| 1.5 | 未認証アクセス拒否 | `ApplicationController#authenticate_request!` | すべての保護エンドポイント | - |
| 1.6 | プロフィール閲覧 | `UsersController#show` | `GET /api/users/:id` | - |
| - | FP一覧取得 | `UsersController#index` | `GET /api/financial_planners` | - |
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
        return "日曜日は営業していません" if sunday?
        return "00分または30分である必要があります" unless valid_interval?
        weekday? ? "平日は10:00から17:30の間である必要があります" : "土曜日は11:00から14:30の間である必要があります"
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
# app/use_cases/application_services/create_reservation.rb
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
          raise TimeSlotNotFoundError, "ID #{time_slot_id} の予約枠が見つかりません"
        rescue Reservation::TimeSlotAlreadyReservedError
          raise TimeSlotNotAvailableError, "予約枠は既に予約されています"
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

### インフラ層コンポーネント

#### Infrastructure::JwtDecoder

**責任と境界**
- **主要責任:** JWTトークンの署名検証、期限チェック、ペイロード抽出
- **ドメイン境界:** インフラ層（技術的実装詳細）
- **データ所有権:** なし（ステートレス）
- **トランザクション境界:** なし（純粋関数）

**依存関係**
- **インバウンド:** `Authenticatable` Concern（プレゼンテーション層）
- **アウトバウンド:** `jwt` gem（外部ライブラリ）
- **外部:** なし（ドメインモデル非依存）

**契約定義**

**JWT検証インターフェース:**
```ruby
# app/infrastructure/jwt_decoder.rb
module Infrastructure
  class JwtDecoder
    class DecodeError < StandardError; end

    SECRET_KEY = Rails.application.credentials.secret_key_base.freeze

    # JWTトークンをデコードしてペイロードを取得
    # @param token [String] JWTトークン
    # @return [HashWithIndifferentAccess] デコードされたペイロード { user_id: 1, exp: ... }
    # @raise [DecodeError] トークンが無効または期限切れ
    def self.decode(token)
      return nil if token.blank?

      decoded = JWT.decode(token, SECRET_KEY)[0]
      HashWithIndifferentAccess.new(decoded)
    rescue JWT::DecodeError, JWT::ExpiredSignature => e
      raise DecodeError, e.message
    end

    # ペイロードをエンコードしてJWTトークンを生成
    # @param payload [Hash] エンコードするデータ（例: { user_id: 1 }）
    # @param exp [Time] 有効期限（デフォルト: 24時間後）
    # @return [String] JWTトークン
    def self.encode(payload, exp = 24.hours.from_now)
      payload[:exp] = exp.to_i
      JWT.encode(payload, SECRET_KEY)
    end
  end
end
```

**事前条件:**
- `token`が文字列または`nil`
- `SECRET_KEY`が設定済み

**事後条件:**
- 成功時、ペイロード（Hash）が返される
- トークンが`nil`または空の場合、`nil`を返す
- 検証失敗時、`DecodeError`が発生

**不変条件:**
- ドメインモデル（`User`）に依存しない
- 純粋な技術的検証のみを実施
- ステートレス（トークン有効期限はペイロードに含まれる）

### プレゼンテーション層コンポーネント（横断的関心事）

#### Authenticatable Concern

**責任と境界**
- **主要責任:** HTTPリクエストの認証・認可を提供する横断的関心事
- **ドメイン境界:** プレゼンテーション層（Controller）
- **データ所有権:** なし（JWT検証をインフラ層に委譲、user_idからUserエンティティ取得）
- **トランザクション境界:** なし（読み取りのみ）

**依存関係**
- **インバウンド:** `ApplicationController`（include経由）、すべてのAPIコントローラー
- **アウトバウンド:** `Infrastructure::JwtDecoder`（JWT検証）、`User`モデル（ドメイン層）
- **外部:** HTTPヘッダー（`Authorization: Bearer <token>`）

**契約定義**

**Concernインターフェース:**
```ruby
# app/controllers/concerns/authenticatable.rb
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
    token = extract_token_from_header
    payload = Infrastructure::JwtDecoder.decode(token)
    @current_user = User.find(payload["user_id"])
  rescue Infrastructure::JwtDecoder::DecodeError => e
    raise AuthenticationError, "認証エラー: #{e.message}"
  rescue Infrastructure::JwtDecoder::ExpiredSignatureError => e
    raise AuthenticationError, e.message
  rescue ActiveRecord::RecordNotFound
    raise AuthenticationError, "ユーザーが見つかりません"
  end

  def authorize_financial_planner!
    raise AuthenticationError, 'アクセス権限がありません' unless current_user&.financial_planner?
  end

  private

  def extract_token_from_header
    header = request.headers["Authorization"]
    raise AuthenticationError, "Authorizationヘッダーがありません" if header.blank?

    parts = header.split(" ")
    raise AuthenticationError, "トークン形式が不正です" if parts.first != "Bearer" || parts.last.blank?

    parts.last
  end
end
```

**事前条件:**
- リクエストに`Authorization: Bearer <token>`ヘッダーが含まれる（認証が必要なアクションの場合）

**事後条件:**
- `authenticate_request!`成功時、`@current_user`が設定される
- `authenticate_request!`失敗時、`AuthenticationError`が発生し、`rescue_from`で401エラーを返す
- `authorize_financial_planner!`成功時、`current_user.financial_planner?`がtrueであることが保証される

**設計の特徴:**
- **before_actionを使わない:** 各アクションで明示的に呼び出す（コールバック地獄回避）
- **例外ベース:** `rescue_from`で集中的にエラーハンドリング
- **publicメソッド:** `authenticate_request!`、`authorize_financial_planner!`、`current_user`はアクションから呼び出すため公開
- **privateメソッド:** `extract_token_from_header`は内部実装の詳細

**責任の分離:**
- **HTTPヘッダー抽出:** `extract_token_from_header`（プレゼンテーション層）
- **JWT検証:** `Infrastructure::JwtDecoder`（インフラ層）に委譲
- **ユーザー取得:** `User.find`（ドメイン層）
- **role判定:** `User#financial_planner?`（ドメイン層）に委譲

### 認証・認可管理（プレゼンテーション層）

#### ApplicationController

**責任と境界**
- **主要責任:** すべてのAPIコントローラーの基底クラスとして、共通機能（認証Concern）を提供
- **ドメイン境界:** プレゼンテーション層（HTTP）
- **データ所有権:** なし
- **トランザクション境界:** なし

**依存関係**
- **インバウンド:** すべてのAPIコントローラー（`UsersController`, `TimeSlotsController`, `ReservationsController`）
- **アウトバウンド:** `Authenticatable` Concern
- **外部:** なし

**契約定義**

**コントローラーインターフェース:**
```ruby
# app/controllers/application_controller.rb
class ApplicationController < ActionController::API
  include Authenticatable
end
```

**使用例（各コントローラー）:**
```ruby
# app/controllers/api/users_controller.rb
module Api
  class UsersController < ApplicationController
    def index
      authenticate_request!  # 明示的に認証を呼び出す

      users = User.all
      render json: users
    end
  end
end

# app/controllers/api/time_slots_controller.rb
module Api
  class TimeSlotsController < ApplicationController
    def create
      authenticate_request!        # 認証
      authorize_financial_planner! # FP権限チェック

      time_slot = current_user.time_slots.create!(time_slot_params)
      render json: time_slot, status: :created
    end

    private

    def time_slot_params
      params.require(:time_slot).permit(:start_time, :end_time)
    end
  end
end
```

**設計方針:**
- **before_action不使用:** コールバック地獄を回避するため、各アクションで明示的に認証メソッドを呼び出す
- **Concernによる共通化:** `Authenticatable` Concernで認証ロジックを集約
- **例外による制御:** 認証失敗時は例外を発生させ、処理を自動的に中断

### ユーザー管理ドメイン

#### User（モデル）

**責任と境界**
- **主要責任:** 顧客・FP両方のユーザーデータ管理、予約の所有（顧客として）、予約枠の所有（FPとして）
- **ドメイン境界:** ユーザー管理サブドメイン（roleによる役割分離）
- **データ所有権:** ユーザープロフィール情報（`name`, `role`）、関連する予約、予約枠
- **トランザクション境界:** ユーザー作成・更新は単一トランザクション

**依存関係**
- **インバウンド:** `UsersController`, `TimeSlotsController`, `ReservationsController`, `ApplicationController`
- **アウトバウンド:** `Reservation`（has_many関連）、`TimeSlot`（has_many関連、FPの場合のみ使用）
- **外部:** なし

**契約定義**

**データモデル契約:**
```ruby
# app/models/user.rb
class User < ApplicationRecord
  # roleベースの区分（enum）
  enum role: { customer: 0, financial_planner: 1 }

  # アソシエーション
  has_many :reservations, dependent: :destroy  # 顧客としての予約
  has_many :time_slots, dependent: :destroy    # FPとしての予約枠

  # バリデーション
  validates :name, presence: { message: "を入力してください" }, length: { maximum: 255, message: "は255文字以内で入力してください" }
  validates :role, presence: { message: "を選択してください" }

  # roleスコープ
  scope :financial_planners, -> { where(role: :financial_planner) }
  scope :customers, -> { where(role: :customer) }
end
```

**バリデーション:**
- `name`: 必須（「を入力してください」）、最大255文字（「は255文字以内で入力してください」）
- `role`: 必須（「を選択してください」）、`customer` または `financial_planner`

**role（役割）:**
- `customer` (0): 一般ユーザー、予約を作成する
- `financial_planner` (1): FP、予約枠を作成・管理する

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
| POST | /api/users | `{ "name": "田中太郎", "role": "customer" }` または `{ "name": "山田FP", "role": "financial_planner" }` | `{ "id": 1, "name": "田中太郎", "role": "customer", "created_at": "..." }` | 422（バリデーションエラー） |
| GET | /api/users/:id | - | `{ "id": 1, "name": "田中太郎", "role": "customer", "created_at": "..." }` | 401（未認証）、404（未存在） |
| GET | /api/financial_planners | - | `[{ "id": 2, "name": "山田FP", "role": "financial_planner", ... }, ...]`（UsersController#indexにルーティング） | 401（未認証） |

**ビジネスルール:**
- `index`アクション: `/api/financial_planners` からアクセスされた場合、`User.financial_planners` スコープを使用し、常にFP roleのユーザーのみ返す
- `show`アクション: role問わず、指定されたIDのユーザーを返す
- `create`アクション: 認証不要（公開エンドポイント、ユーザー登録用）
- `show`, `index`アクション: 認証必須（`authenticate_request!`で保護）

**ログイン（認証）エンドポイント:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/login | `{ "user_id": 1 }` | `{ "token": "eyJhbGciOiJ...", "user": { "id": 1, "name": "田中太郎", "role": "customer", ... } }` | 404（ユーザー不存在） |

**ログイン実装例:**
```ruby
# app/controllers/api/sessions_controller.rb
module Api
  class SessionsController < ApplicationController
    skip_before_action :authenticate_request!, only: [:create]

    def create
      user = User.find_by(id: params[:user_id])

      if user
        token = Infrastructure::JwtDecoder.encode(user_id: user.id)
        render json: { token: token, user: user }, status: :ok
      else
        render json: { error: 'ユーザーが見つかりません' }, status: :not_found
      end
    end
  end
end
```

**FP一覧エンドポイント（ルーティングエイリアス）:**
| メソッド | エンドポイント | コントローラー#アクション | リクエスト | レスポンス | エラー |
|---------|--------------|------------------------|-----------|----------|--------|
| GET | /api/financial_planners | UsersController#index | - | `[{ "id": 2, "name": "山田FP", "role": "financial_planner", ... }, ...]` | 401（未認証） |

**注記:** `/api/financial_planners` は `UsersController#index` にルーティングされ、常にFP roleのユーザー（`User.financial_planners`スコープ）のみを返す。**認証必須**（`authenticate_request!`で保護）。

### 予約枠管理ドメイン

#### TimeSlot（モデル）

**責任と境界**
- **主要責任:** 予約可能な時間枠のデータ管理と予約状態の追跡
- **ドメイン境界:** 予約枠管理サブドメイン
- **データ所有権:** 時間枠情報（`start_time`, `reserved`）
- **トランザクション境界:** 予約枠作成は単一トランザクション、予約作成時の`reserved`更新は予約トランザクションの一部

**依存関係**
- **インバウンド:** `TimeSlotsController`, `ReservationsController`
- **アウトバウンド:** `User`（belongs_to関連、FPユーザーのみ）、`Reservation`（has_one関連）
- **外部:** なし

**契約定義**

**データモデル契約:**
```ruby
# app/models/time_slot.rb
class TimeSlot < ApplicationRecord
  # エイリアスで意味的な明確さを向上（実際のカラムは user_id）
  belongs_to :financial_planner, class_name: 'User', foreign_key: 'user_id'
  has_one :reservation, dependent: :destroy

  validates :start_time, presence: { message: "を入力してください" }
  validates :reserved, inclusion: { in: [true, false], message: "はtrueまたはfalseである必要があります" }
  validates :start_time, uniqueness: { scope: :user_id, message: "は既にこのファイナンシャルプランナーに登録されています" }
  validates_with TimeSlotValidator
  validate :financial_planner_must_be_fp

  # 終了時刻を計算（開始時刻 + 30分）
  def end_time
    start_time + 30.minutes
  end

  # 利用可能枠のみを取得
  scope :available, -> { where(reserved: false) }

  # 特定のFPの枠を取得
  scope :for_financial_planner, ->(user_id) { where(user_id: user_id) }

  private

  def financial_planner_must_be_fp
    unless financial_planner&.financial_planner?
      errors.add(:financial_planner, "はファイナンシャルプランナーである必要があります")
    end
  end
end
```

**バリデーション:**
- `start_time`: 必須（「を入力してください」）、FPユーザーごとに一意（「は既にこのファイナンシャルプランナーに登録されています」）
- `reserved`: boolean（デフォルト`false`、「はtrueまたはfalseである必要があります」）
- `financial_planner`: FP role（`role: financial_planner`）を持つユーザーであることが必須（「はファイナンシャルプランナーである必要があります」）
- カスタムバリデーション: `TimeSlotValidator`による営業時間ルール検証（日本語エラーメッセージ）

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
# app/models/validators/time_slot_validator.rb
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
- **アウトバウンド:** `TimeSlot`モデル、`User`モデル
- **外部:** なし

**APIコントラクト:**
| メソッド | エンドポイント | リクエスト | レスポンス | エラー |
|---------|--------------|-----------|----------|--------|
| POST | /api/time_slots | `{ "user_id": 1, "start_time": "2025-11-10T10:00:00+09:00" }` | `{ "id": 1, "user_id": 1, "start_time": "...", "reserved": false }` | 403（FP権限なし）、422（営業時間外・間隔不正）、409（重複） |
| GET | /api/time_slots | クエリパラメータ: `user_id`, `reserved` | `[{ "id": 1, "user_id": 1, "user": { "name": "山田FP" }, ... }]` | - |
| GET | /api/time_slots/:id | - | `{ "id": 1, "user_id": 1, "user": { "name": "山田FP", ... }, ... }` | 404 |
| DELETE | /api/time_slots/:id | - | `204 No Content` | 403（FP権限なし）、404、409（予約済み） |

**ビジネスルール:**
- `create`/`destroy`アクション: `authorize_financial_planner!`で認可チェック（FP権限が必要）
- `create`アクション: `current_user`が作成する予約枠の所有者となる（リクエストの`user_id`は無視し、`current_user.id`を使用）
- `destroy`アクション: `time_slot.reservation`が存在する場合、HTTP 409で削除を拒否

### 予約管理ドメイン

#### Reservation（モデル - 集約ルート）

**責任と境界**
- **主要責任:** ユーザーとFPの予約データの管理、`TimeSlot.reserved`状態の整合性保証（明示的メソッドで実現）
- **ドメイン境界:** 予約管理サブドメイン
- **データ所有権:** 予約情報（`user_id`, `time_slot_id`の関連付け）、関連する`TimeSlot`の`reserved`状態
- **トランザクション境界:** 予約作成・削除時は`TimeSlot#reserved`更新を含む単一トランザクション（明示的メソッド内で管理）

**依存関係**
- **インバウンド:** `UseCases::ApplicationServices::Reservations::CreateReservation`
- **アウトバウンド:** `User`（belongs_to関連：予約者）、`TimeSlot`（belongs_to関連）、FPユーザー（through time_slot）
- **外部:** なし

**契約定義**

**データモデル契約（中間アプローチ - コールバックなし）:**
```ruby
# app/models/reservation.rb
class Reservation < ApplicationRecord
  belongs_to :user                     # 予約者（顧客）
  belongs_to :time_slot
  has_one :financial_planner, through: :time_slot, source: :user  # FPユーザー

  validates :user_id, presence: { message: "を入力してください" }
  validates :time_slot_id, presence: { message: "を入力してください" }, uniqueness: { message: "は既に予約されています" }

  # 明示的なファクトリーメソッド（予約作成 + 枠のreserved更新）
  # @param user [User] 予約するユーザー
  # @param time_slot_id [Integer] 予約枠ID
  # @return [Reservation] 作成された予約
  # @raise [TimeSlotAlreadyReservedError] 既に予約済みの枠
  def self.create_with_time_slot!(user:, time_slot_id:)
    transaction do
      # 悲観的ロックで排他制御
      locked_slot = TimeSlot.lock.find(time_slot_id)
      raise TimeSlotAlreadyReservedError if locked_slot.reserved?

      # 予約作成とreserved更新（明示的）
      reservation = create!(user: user, time_slot: locked_slot)
      locked_slot.update!(reserved: true)
      reservation
    end
  end

  # 明示的な削除メソッド（予約削除 + 枠の解放）
  # @return [void]
  def destroy_and_release_slot!
    transaction do
      time_slot.update!(reserved: false)
      destroy!
    end
  end

  class TimeSlotAlreadyReservedError < StandardError; end
end
```

**バリデーション:**
- `user_id`: 必須（「を入力してください」）、外部キー制約
- `time_slot_id`: 必須（「を入力してください」）、一意（「は既に予約されています」、1つの枠に1つの予約のみ）

**状態管理:**
- **状態:** Confirmed（本フェーズではキャンセル機能なし）
- **永続化:** `reservations`テーブル
- **同時実行:** `time_slot_id`のユニーク制約とトランザクションで競合を防止

**集約ルートとしての責任（中間アプローチ）:**
- **不変条件の保証:** `TimeSlot.reserved = true` ⇔ 対応する`Reservation`が存在（明示的メソッドで保証）
- **明示的メソッド:** `create_with_time_slot!`で予約作成 + `reserved`更新を単一トランザクションで実行
- **明示的削除:** `destroy_and_release_slot!`で予約削除 + 枠解放を単一トランザクションで実行
- **コールバック回避:** `after_create`/`after_destroy`を使用せず、明示的メソッドで整合性を保証（コールバック地獄を回避）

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
| POST | /api/reservations | `{ "time_slot_id": 5 }` | `{ "id": 1, "user_id": 1, "time_slot_id": 5, "created_at": "..." }` | 404（枠不存在）, 409（予約済み）, 422 |
| GET | /api/reservations | クエリパラメータ: `user_id`（顧客ID）または `financial_planner_id`（FPユーザーID） | `[{ "id": 1, "user": {...}, "time_slot": {...}, "financial_planner": {...} }]` | - |
| GET | /api/reservations/:id | - | `{ "id": 1, "user": {...}, "time_slot": {...}, "financial_planner": {...} }` | 404 |

**注記:**
- POSTリクエストの`user_id`は不要（`current_user`が予約者となる）
- GET（一覧）の`financial_planner_id`は、FP role を持つ`user_id`を指定

**アプリケーションサービス連携（create action）:**
```ruby
# app/controllers/api/reservations_controller.rb (create action)
def create
  service = UseCases::ApplicationServices::Reservations::CreateReservation.new
  reservation = service.call(user: current_user, time_slot_id: params[:time_slot_id])

  render json: reservation, status: :created
rescue UseCases::ApplicationServices::Reservations::CreateReservation::TimeSlotNotFoundError
  render json: { error: '予約枠が見つかりません' }, status: :not_found
rescue UseCases::ApplicationServices::Reservations::CreateReservation::TimeSlotNotAvailableError
  render json: { error: '指定された予約枠は既に予約されています' }, status: :conflict
rescue ActiveRecord::RecordInvalid => e
  render json: { errors: e.record.errors }, status: :unprocessable_entity
end
```

**責任の分離:**
- **HTTPレスポンス処理:** コントローラーの責任
- **トランザクション管理:** ドメインモデルの明示的メソッド（`create_with_time_slot!`, `destroy_and_release_slot!`）
- **ビジネスルール:** ドメインモデル（`Reservation`）の責任

## データモデル

### 物理データモデル

本システムは以下の3つのテーブルで構成される。スキーマは`db/Schemafile`（Ridgepole）で管理する。

```mermaid
erDiagram
    users ||--o{ reservations : "has_many (customer)"
    users ||--o{ time_slots : "has_many (financial_planner)"
    time_slots ||--o| reservations : "has_one"

    users {
        bigint id PK
        string name
        integer role "0:customer, 1:financial_planner"
        datetime created_at
        datetime updated_at
    }

    time_slots {
        bigint id PK
        bigint user_id FK "FPユーザーのID"
        datetime start_time
        boolean reserved
        datetime created_at
        datetime updated_at
    }

    reservations {
        bigint id PK
        bigint user_id FK "顧客ユーザーのID"
        bigint time_slot_id FK
        datetime created_at
        datetime updated_at
    }
```

#### usersテーブル

**目的:** 顧客・ファイナンシャルプランナー両方のユーザー情報を保存（roleで区分）

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | ユーザーID |
| name | string(255) | NOT NULL | ユーザー名 |
| role | integer | NOT NULL, DEFAULT 0 | 役割（0: customer, 1: financial_planner） |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)
- INDEX (`role`) - roleによるフィルタリング用

**Ridgepole定義:**
```ruby
create_table "users", force: :cascade do |t|
  t.string "name", null: false, limit: 255
  t.integer "role", null: false, default: 0
  t.timestamps

  t.index ["role"], name: "index_users_on_role"
end
```

**制約:**
- `role`: 0（customer）または 1（financial_planner）

#### time_slotsテーブル

**目的:** FPの予約可能な時間枠を保存（user_id はFPユーザーのIDを参照）

| カラム名 | 型 | 制約 | 説明 |
|---------|---|------|------|
| id | bigint | PK, AUTO_INCREMENT | 時間枠ID |
| user_id | bigint | FK, NOT NULL | FPユーザーID（外部キー、users.id、role=financial_plannerのみ） |
| start_time | datetime | NOT NULL | 開始時刻 |
| reserved | boolean | NOT NULL, DEFAULT false | 予約済みフラグ |
| created_at | datetime | NOT NULL | 作成日時 |
| updated_at | datetime | NOT NULL | 更新日時 |

**インデックス:**
- PRIMARY KEY (`id`)
- UNIQUE INDEX (`user_id`, `start_time`) - 重複予約枠防止
- INDEX (`reserved`) - 利用可能枠検索用

**外部キー制約:**
- `user_id` → `users.id` (ON DELETE CASCADE)

**Ridgepole定義:**
```ruby
create_table "time_slots", force: :cascade do |t|
  t.bigint "user_id", null: false
  t.datetime "start_time", null: false
  t.boolean "reserved", default: false, null: false
  t.timestamps

  t.index ["user_id", "start_time"], unique: true, name: "index_time_slots_on_user_and_start_time"
  t.index ["reserved"], name: "index_time_slots_on_reserved"
end

add_foreign_key "time_slots", "users", on_delete: :cascade
```

**注記:** `user_id`はFP role（role=1）を持つユーザーのIDを参照する。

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
- **Userアグリゲート（顧客）:** User（role=customer） + Reservations（予約削除時はユーザー削除と連動）
- **Userアグリゲート（FP）:** User（role=financial_planner） + TimeSlots + 関連Reservations（FP削除時はすべて連動削除）
- **Reservationトランザクション:** Reservation作成 + TimeSlot.reserved更新（ACID保証、悲観的ロックで同時実行制御）

**不変条件:**
1. `time_slots.reserved = true` ⇔ 対応する`reservation`レコードが存在
2. 1つの`time_slot`に対して最大1つの`reservation`のみ存在可能
3. `time_slots.start_time`は営業時間ルールに準拠（バリデーションで強制）
4. 同一FPユーザー・同一時刻の`time_slot`は1つのみ存在可能（ユニーク制約で強制）
5. `time_slots.user_id`はFP role（role=1）を持つユーザーのみ参照可能（アプリケーション層でバリデーション）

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
  "error": "JSONフォーマットが不正です"
}
```
- **クライアント対応:** リクエスト形式を修正して再送信

**401 Unauthorized:**
- **発生条件:** 認証が必要なエンドポイントに未認証でアクセス
- **応答例:**
```json
{
  "error": "認証が必要です"
}
```
- **クライアント対応:** ログインエンドポイント（`POST /api/login`）でセッション確立後に再試行

**404 Not Found:**
- **発生条件:** 指定されたリソースIDが存在しない
- **応答例:**
```json
{
  "error": "リソースが見つかりません"
}
```
- **クライアント対応:** 正しいリソースIDを使用、またはリソース一覧から選択

**409 Conflict:**
- **発生条件:** リソースの現在の状態と競合（既に予約済みの枠を予約、予約済みの枠を削除、重複予約枠作成）
- **応答例（予約競合）:**
```json
{
  "error": "指定された予約枠は既に予約されています"
}
```
- **応答例（重複予約枠）:**
```json
{
  "error": "指定された時刻の予約枠は既にこのファイナンシャルプランナーに登録されています"
}
```
- **クライアント対応:** 別の利用可能な枠を選択、または現在の状態を再取得

**422 Unprocessable Entity:**
- **発生条件:** バリデーションエラー（営業時間外、30分間隔不正、必須フィールド欠如など）
- **応答例:**
```json
{
  "errors": {
    "start_time": ["日曜日は営業していません", "00分または30分である必要があります"],
    "name": ["を入力してください"]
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
  "error": "サーバー内部エラーが発生しました"
}
```
- **ログ記録:** 完全なスタックトレースとリクエスト詳細をRailsログに記録
- **クライアント対応:** しばらく待ってから再試行、繰り返す場合はサポートに連絡

**503 Service Unavailable:**
- **発生条件:** データベース接続失敗、外部サービス停止
- **応答例:**
```json
{
  "error": "サービスが一時的に利用できません"
}
```
- **クライアント対応:** 指数バックオフで再試行

#### ビジネスロジックエラー（422）

営業時間外予約枠作成など、ビジネスルール違反は422で返す。

**応答例（営業時間外）:**
```json
{
  "errors": {
    "start_time": ["平日は10:00から17:30の間である必要があります"]
  }
}
```

**応答例（30分間隔不正）:**
```json
{
  "errors": {
    "start_time": ["00分または30分である必要があります"]
  }
}
```

### 監視とロギング

**エラートラッキング:**
- すべての5xxエラーはRailsログ（`log/production.log`）に記録
- 4xxエラーは簡潔にログ記録（デバッグ時のみ詳細）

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

本システムは、RSpec、FactoryBot、Shoulda Matchersを使用した4層のテスト戦略を採用する。

### ユースケーステスト（spec/use_cases/）

**対象:** アプリケーション層のビジネスユースケース

**重要テストケース:**

1. **CreateReservation（spec/use_cases/application_services/create_reservation_spec.rb）:**
   - 有効なパラメータで予約が作成されること
   - 予約作成後、`TimeSlot.reserved`が`true`に更新されること
   - 存在しない`time_slot_id`で`TimeSlotNotFoundError`が発生すること
   - 既に予約済みの枠で`TimeSlotNotAvailableError`が発生すること

### インフラテスト（spec/infrastructure/）

**対象:** インフラ層の技術サービス

**重要テストケース:**

1. **JwtDecoder（spec/infrastructure/jwt_decoder_spec.rb）:**
   - 有効なトークンでペイロードが返されること
   - `nil`トークンで`nil`が返されること
   - 無効な署名で`DecodeError`が発生すること
   - 期限切れで`DecodeError`が発生すること
   - `encode`メソッドがJWTトークンを生成すること
   - 生成したトークンがデコード可能であることを検証

### モデルテスト（spec/models/）

**対象:** Active Recordモデルのバリデーション、アソシエーション、ビジネスロジック

**重要テストケース:**

1. **User（spec/models/user_spec.rb）:**
   - バリデーション: `name`が必須であることを検証（Shoulda Matchers使用）
   - アソシエーション: `has_many :reservations`を検証（Shoulda Matchers使用）

2. **User（FP role）（spec/models/user_spec.rb）:**
   - バリデーション: `name`, `role`が必須であることを検証
   - アソシエーション: `has_many :time_slots`, `has_many :reservations`を検証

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

5. **TimeSlotValidator（spec/models/validators/time_slot_validator_spec.rb）:**
   - 各営業時間ルールを独立してテスト
   - 境界値テスト（9:30, 10:00, 17:30, 18:00など）

### コントローラテスト（spec/requests/）

**対象:** APIエンドポイントのHTTPレスポンス、ステータスコード、認証、エラーハンドリング

**重要テストケース:**

1. **UsersController（spec/requests/api/users_spec.rb）:**
   - `POST /api/users`: 有効なパラメータで201が返ること
   - `POST /api/users`: 無効なパラメータで422が返ること
   - `GET /api/users/:id`: 認証済みで存在するユーザーで200が返ること
   - `GET /api/users/:id`: 未認証で401が返ること
   - `GET /api/users/:id`: 存在しないIDで404が返ること
   - `GET /api/financial_planners`: 認証済みでFP roleのユーザーのみが返ること
   - `GET /api/financial_planners`: customer roleのユーザーが含まれないこと
   - `GET /api/financial_planners`: 未認証で401が返ること

2. **TimeSlotsController（spec/requests/api/time_slots_spec.rb）:**
   - `POST /api/time_slots`: FP認証済みで有効な時刻の枠が作成できること（201）
   - `POST /api/time_slots`: 未認証で401が返ること
   - `POST /api/time_slots`: 日曜日の枠で422が返ること
   - `POST /api/time_slots`: 営業時間外の枠で422が返ること
   - `POST /api/time_slots`: 30分間隔でない枠で422が返ること
   - `POST /api/time_slots`: 既存の枠と重複する時刻で409が返ること
   - `GET /api/time_slots`: クエリパラメータ（`financial_planner_id`, `reserved`）でフィルタリングできること
   - `DELETE /api/time_slots/:id`: 予約済みの枠で409が返ること
   - `DELETE /api/time_slots/:id`: 未予約の枠で204が返ること

3. **ReservationsController（spec/requests/api/reservations_spec.rb）:**
   - `POST /api/reservations`: ユーザー認証済みで利用可能な枠を予約できること（201）
   - `POST /api/reservations`: 未認証で401が返ること
   - `POST /api/reservations`: 既に予約済みの枠で409が返ること
   - `POST /api/reservations`: 存在しない枠IDで404が返ること
   - `POST /api/reservations`: 予約作成後、枠が`reserved: true`に更新されること
   - `GET /api/reservations`: `user_id`パラメータでユーザーの予約一覧が取得できること
   - `GET /api/reservations`: `financial_planner_id`パラメータでFPの予約一覧が取得できること

4. **ApplicationController（spec/requests/api/authentication_spec.rb）:**
   - `POST /api/login`: 有効なユーザーIDでログインできること（JWTトークンが返ること）
   - `POST /api/login`: 有効なFP IDでログインできること
   - `DELETE /api/logout`: ログアウト後、トークンが無効化されること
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

- **ユースケース層:** 100%（すべてのアプリケーションサービス、横断的関心事）
- **インフラ層:** 100%（すべての技術サービス）
- **モデル:** 100%（すべてのバリデーション、アソシエーション、メソッド）
- **コントローラー:** 90%以上（主要なハッピーパス、エラーケース）
- **統合テスト:** 主要ユーザーフロー3パターン以上

## 型チェック戦略

本システムは、RBS（Ruby Signature）とSteep静的型チェッカーを使用して、実行前に型の整合性を検証する。動的テスト（RSpec）と静的型チェック（Steep）を組み合わせることで、包括的な品質保証を実現する。

### 型システムの目的

- **早期エラー検出:** 実行前に型の不整合を発見し、バグを未然に防ぐ
- **ドキュメント効果:** メソッドシグネチャが明示的なドキュメントとして機能
- **リファクタリング支援:** 型エラーを通じて変更の影響範囲を把握
- **IDE補完強化:** エディタの補完機能を向上させ、開発効率を改善

### 型定義ファイル配置

型定義ファイルは`sig/`ディレクトリ配下に、ソースコードと同じディレクトリ構造で配置する。

```
sig/
├── application_record.rbs          # ApplicationRecord型定義
├── application_controller.rbs      # ApplicationController型定義
├── models/
│   ├── user.rbs                    # Userモデル型定義
│   ├── time_slot.rbs               # TimeSlotモデル型定義
│   └── reservation.rbs             # Reservationモデル型定義
├── controllers/
│   └── api/
│       ├── users_controller.rbs
│       ├── time_slots_controller.rbs
│       └── reservations_controller.rbs
├── validators/
│   └── time_slot_validator.rbs
├── use_cases/
│   └── create_reservation.rbs
└── infrastructure/
    └── jwt_decoder.rbs
```

### 型チェック対象

**チェック対象:**
- `app/models/` - すべてのドメインモデル
- `app/controllers/` - すべてのAPIコントローラー
- `app/validators/` - カスタムバリデーター
- `app/use_cases/` - アプリケーションサービス
- `app/infrastructure/` - インフラストラクチャサービス

**チェック除外:**
- `app/mailers/` - 本プロジェクトでは使用しないため
- `app/jobs/` - 本プロジェクトでは使用しないため

### 型定義の例

**Userモデル（sig/models/user.rbs）:**
```rbs
class User < ApplicationRecord
  attr_accessor id: Integer
  attr_accessor email: String
  attr_accessor name: String
  attr_accessor role: String
  attr_accessor created_at: Time
  attr_accessor updated_at: Time

  def customer?: () -> bool
  def financial_planner?: () -> bool

  # Associations
  def time_slots: () -> ActiveRecord::Associations::CollectionProxy[TimeSlot]
  def reservations: () -> ActiveRecord::Associations::CollectionProxy[Reservation]
end
```

**UsersController（sig/controllers/api/users_controller.rbs）:**
```rbs
module Api
  class UsersController < ApplicationController
    def create: () -> void
    def show: () -> void
    def me: () -> void

    private

    def user_params: () -> ActionController::Parameters
  end
end
```

**CreateReservationユースケース（sig/use_cases/create_reservation.rbs）:**
```rbs
module UseCases
  class CreateReservation
    def initialize: (user: User, time_slot_id: Integer) -> void
    def call: () -> Reservation
  end
end
```

### Steepfile設定

**型チェック設定（Steepfile）:**
```ruby
target :app do
  signature "sig"
  check "app"

  # 型チェック対象から除外
  ignore "app/mailers/**/*.rb"
  ignore "app/jobs/**/*.rb"

  configure_code_diagnostics(D::Ruby.strict)
end
```

### 型チェック実行

**ローカル開発環境:**
```bash
# devcontainer内で実行
docker compose -f .devcontainer/docker-compose.yml exec app bin/typecheck

# または直接Steepを実行
docker compose -f .devcontainer/docker-compose.yml exec app bundle exec steep check
```

**期待される出力:**
```
# Type checking files:

....

No type error detected. 🫖
```

### 開発ワークフロー

1. **新規モデル作成時:**
   - `app/models/user.rb`を作成
   - `sig/models/user.rbs`を同時に作成
   - 型チェック実行: `bin/typecheck`

2. **メソッド追加時:**
   - Rubyコードにメソッドを追加
   - 対応する`.rbs`ファイルにシグネチャを追加
   - 型チェック実行: `bin/typecheck`

3. **リファクタリング時:**
   - 型チェックを実行して変更前の状態を確認
   - コード変更
   - 型エラーを修正しながら影響範囲を把握

### CI/CD統合

**GitHub Actions（.github/workflows/ci.yml）:**
```yaml
- name: Run tests
  run: bundle exec rspec
- name: Run type check
  run: bin/typecheck
- name: Run RuboCop
  run: bin/rubocop
- name: Run Brakeman
  run: bin/brakeman
```

すべてのプルリクエストで自動的にテストスイート、型チェック、コード品質チェック、セキュリティスキャンを実行する。
