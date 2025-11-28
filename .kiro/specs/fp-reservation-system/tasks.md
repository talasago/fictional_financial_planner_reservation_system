# 実装計画

## タスク一覧

- [ ] 1. 基盤となる認証とユーザー管理機能を構築する

- [ ] 1.1 データベーススキーマを定義し、ユーザーテーブルを作成する
- [ ] 1.1.1 スキーマ定義と適用
  - Ridgepoleで`users`テーブルを定義（id, name, role, timestamps）
  - `role`カラムを整数型で定義（0: customer, 1: financial_planner）
  - データベーススキーマを適用してテーブルを作成
  - _Requirements: 1.1, 1.2, 5.1, 5.2_

- [ ] 1.2 ユーザーモデルを実装し、基本的なバリデーションとrole機能を追加する
- [x] 1.2.1 モデル実装
  - `User`モデルクラスを作成
  - `role`のenum定義（customer, financial_planner）
  - 名前の必須バリデーションと文字数制限を実装
  - roleのバリデーションを実装
  - FP一覧取得用のスコープを定義
  - _Requirements: 1.1, 1.2, 5.1, 5.2_


- [ ] 1.3 JWT認証インフラストラクチャを構築する
- [x] 1.3.1 JWT実装
  - jwt gemをGemfileに追加してインストール
  - JWTトークンのエンコード・デコード機能を実装
  - トークンの署名検証と有効期限チェック機能を実装
  - 例外ハンドリング（無効なトークン、期限切れ）を実装
  - _Requirements: 1.3, 1.4, 1.5_


- [x] 1.4 Authenticatable Concernを実装する
- [x] 1.4.1 Authenticatable Concern実装
  - Controller Concern（`app/controllers/concerns/authenticatable.rb`）を作成
  - `authenticate_request!`メソッドを実装（public）
    - HTTPヘッダーからトークンを抽出
    - JwtDecoderでトークンをデコード
    - ユーザーIDからUserエンティティを取得
  - `authorize_financial_planner!`メソッドを実装（public）
  - `current_user`をattr_readerで定義
  - `extract_token_from_header`メソッドを実装（private）
  - `AuthenticationError`例外クラスを定義
  - `AuthorizationError`例外クラスを定義
  - `rescue_from AuthenticationError`でエラーハンドリング
  - `rescue_from AuthorizationError`でエラーハンドリング
  - _Requirements: 1.3, 1.5_


- [x] 1.5 ApplicationControllerにAuthenticatable Concernを統合する
- [x] 1.5.1 ApplicationController実装
  - `include Authenticatable`を追加
  - before_actionは使用しない（各アクションで明示的に呼び出す）
  - _Requirements: 1.5_


- [x] 1.6 ユーザー登録APIエンドポイントを実装する
- [x] 1.6.1 ユーザー登録API実装
  - ユーザー作成のルーティングを定義
  - UsersControllerを作成
  - ユーザー作成アクションを実装
  - バリデーションエラー時のレスポンス処理を実装
  - 認証不要（公開エンドポイント）なので`authenticate_request!`を呼ばない
  - _Requirements: 1.1, 1.2, 4.1, 4.2, 4.3_


- [x] 1.7 ログインAPIエンドポイントを実装する
- [x] 1.7.1 ログインAPI実装
  - ログイン用のルーティングを定義
  - SessionsControllerを作成
  - ユーザーIDベースのログイン機能を実装（JWTトークン発行）
  - ユーザー不存在時のエラーハンドリングを実装
  - 認証不要（公開エンドポイント）なので`authenticate_request!`を呼ばない
  - _Requirements: 1.3, 1.4, 4.4_


- [x] 1.8 ユーザープロフィール閲覧とFP一覧取得APIを実装する
- [x] 1.8.1 ユーザー詳細・FP一覧API実装
  - ユーザー詳細取得のルーティングを定義
  - FP一覧取得のルーティングを定義（エイリアス）
  - ユーザー詳細取得アクションを実装
    - アクション内で`authenticate_request!`を明示的に呼び出す
  - FP一覧取得アクションを実装（roleフィルタリング）
    - アクション内で`authenticate_request!`を明示的に呼び出す
  - _Requirements: 1.6, FP一覧取得（追加要件）, 4.6_


- [x] 1.9 ユーザー登録からログインまでのフローをテストする（統合テスト）
  - 新規ユーザー登録から認証トークン取得までの一連の流れを検証
  - 登録したユーザーで保護されたエンドポイントにアクセス可能か検証
  - _Requirements: 1.1, 1.2, 1.3, 1.5_

- [ ] 2. 予約枠管理機能を実装する

- [x] 2.1 予約枠のデータベーススキーマを定義する
- [x] 2.1.1 スキーマ定義と適用
  - Ridgepoleで`time_slots`テーブルを定義
  - カラムを定義（id, user_id, start_time, reserved, timestamps）
  - 外部キー制約を設定（user_id → users.id）
  - ユニーク制約を設定（user_id, start_time）
  - インデックスを設定（検索最適化）
  - _Requirements: 2.1, 5.4_


- [x] 2.2 営業時間ルールをカプセル化するバリューオブジェクトを実装する
- [x] 2.2.1 バリューオブジェクト実装
  - 営業時間判定ロジックを実装
  - 曜日判定機能（平日、土曜、日曜）を実装
  - 時間範囲チェック機能（平日10:00-17:30、土曜11:00-14:30）を実装
  - 30分間隔検証機能を実装
  - エラーメッセージ生成機能を実装
  - _Requirements: 2.2, 2.3, 2.4, 2.5_


- [x] 2.3 予約枠のカスタムバリデーターを実装する
- [x] 2.3.1 カスタムバリデーター実装
  - カスタムバリデータークラスを作成
  - バリューオブジェクトを活用した営業時間検証を実装
  - 日曜日の予約枠を拒否する検証を実装
  - 無効な時間帯・間隔の予約枠を拒否する検証を実装
  - _Requirements: 2.2, 2.3, 2.4, 2.5_


- [x] 2.4 予約枠モデルを実装する
- [x] 2.4.1 TimeSlotモデル実装
  - `TimeSlot`モデルクラスを作成
  - FPユーザーとの関連付けを定義
  - 予約との関連付けを定義
  - 必須項目のバリデーションを実装（日本語エラーメッセージ）
  - カスタムバリデーターを統合
  - 重複チェックバリデーションを実装（データベース制約）
  - FPのみが予約枠を作成できるバリデーションを実装
  - RBS型定義を作成
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 5.3, 5.4_


- [x] 2.5 予約枠のCRUD APIエンドポイントを実装する
- [x] 2.5.1 予約枠API実装
  - 予約枠作成・削除・一覧取得のルーティングを定義
  - TimeSlotsControllerを作成
  - 予約枠作成アクションを実装（FP権限必須）
    - アクション内で`authenticate_request!`を呼び出す
    - アクション内で`authorize_financial_planner!`を呼び出す
  - 予約枠一覧取得アクションを実装（FPフィルタリング、予約状態フィルタリング）
    - アクション内で`authenticate_request!`を呼び出す
  - 予約枠削除アクションを実装（予約済み枠の削除防止）
    - アクション内で`authenticate_request!`を呼び出す
    - アクション内で`authorize_financial_planner!`を呼び出す
  - バリデーションエラー・競合エラーのハンドリングを実装
  - _Requirements: 2.1, 2.6, 2.7, 2.8, 3.1, 4.3, 4.5_


- [x] 2.6 予約枠のCRUD操作フローをテストする（統合テスト）
  - FPユーザーでログイン
  - 予約枠を作成（POST /api/time_slots）
  - 予約枠一覧を取得（GET /api/time_slots）し、作成した枠が含まれることを検証
  - 予約枠を削除（DELETE /api/time_slots/:id）
  - 削除後に一覧から消えていることを検証
  - _Requirements: 2.6, 2.7, 2.8_

- [x] 2.7 予約枠の未来日付バリデーションを実装する
- [x] 2.7.1 未来日付バリデーション実装
  - `Domain::ValueObjects::BusinessHours`に`future?(time)`メソッドを追加
  - `Domain::ValueObjects::BusinessHours`に`build_past_time_message`メソッドを追加
  - `TimeSlot`モデルに`start_time_must_be_future`カスタムバリデーションを追加
  - バリデーション順序を確保（presence → future → business_hours）
  - 過去日付での予約枠作成がHTTP 422で拒否されることをテスト
  - エラーメッセージに「は現在時刻より未来の日時である必要があります」が含まれることをテスト
  - _Requirements: 2.2（新規追加）, 5.3（更新）_

- [ ] 3. 予約管理機能を実装する

- [x] 3.1 予約のデータベーススキーマを定義する
- [x] 3.1.1 スキーマ定義と適用
  - Ridgepoleで`reservations`テーブルを定義
  - カラムを定義（id, user_id, time_slot_id, timestamps）
  - 外部キー制約を設定（user_id → users.id, time_slot_id → time_slots.id）
  - ユニーク制約を設定（time_slot_id）
  - インデックスを設定（検索最適化）
  - _Requirements: 3.2, 5.5, 5.6_


- [ ] 3.2 予約モデルと不変条件保証メソッドを実装する
- [ ] 3.2.1 Reservationモデル実装
  - `Reservation`モデルクラスを作成
  - ユーザーとの関連付けを定義
  - 予約枠との関連付けを定義
  - 必須項目のバリデーションを実装
  - 予約作成と予約枠状態更新を一括で行うファクトリーメソッドを実装
  - 予約削除と予約枠解放を一括で行うメソッドを実装
  - _Requirements: 3.2, 5.5, 5.6, 5.7_


- [ ] 3.3 予約作成ユースケースを実装する
- [ ] 3.3.1 予約作成ユースケース実装
  - アプリケーションサービスクラスを作成
  - トランザクション内での悲観的ロック取得処理を実装
  - 予約枠の存在確認と予約可否チェックを実装
  - 予約作成とreserved状態更新処理を実装
  - 例外変換処理（ドメイン例外への変換）を実装
  - _Requirements: 3.2, 3.3, 3.4_


- [ ] 3.4 予約のCRUD APIエンドポイントを実装する
- [ ] 3.4.1 予約API実装
  - 予約作成・詳細取得・一覧取得のルーティングを定義
  - ReservationsControllerを作成
  - 予約作成アクションを実装（ユースケース呼び出し）
    - アクション内で`authenticate_request!`を呼び出す
  - 予約一覧取得アクションを実装（ユーザーフィルタリング、FPフィルタリング）
    - アクション内で`authenticate_request!`を呼び出す
  - 予約詳細取得アクションを実装
    - アクション内で`authenticate_request!`を呼び出す
  - エラーハンドリング（404、409、422）を実装
  - _Requirements: 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 4.3, 4.4, 4.5_


- [ ] 3.5 予約枠作成から予約完了までのフローをテストする（統合テスト）
  - FPユーザーが予約枠を作成
  - 一般ユーザーが利用可能な予約枠を検索
  - 一般ユーザーが予約を作成
  - 予約後に予約枠が予約済みになることを検証
  - 予約済み枠への予約試行が拒否されることを検証
  - _Requirements: 2.1-2.8, 3.1-3.7_

- [ ] 3.6 予約のCRUD操作フローをテストする（統合テスト）
  - FPユーザーと一般ユーザーを作成してログイン
  - FPが予約枠を作成（POST /api/time_slots）
  - 一般ユーザーが予約枠一覧を取得（GET /api/time_slots）
  - 一般ユーザーが予約を作成（POST /api/reservations）
  - 予約一覧を取得（GET /api/reservations）し、作成した予約が含まれることを検証
  - 予約詳細を取得（GET /api/reservations/:id）
  - _Requirements: 3.2, 3.3, 3.4, 3.5, 3.6, 3.7_
