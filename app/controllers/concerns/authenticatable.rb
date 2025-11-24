# frozen_string_literal: true

# コントローラーでJWT認証・認可を提供するConcern
module Authenticatable
  extend ActiveSupport::Concern

  # カスタムエラークラス
  class AuthenticationError < StandardError; end
  class AuthorizationError < StandardError; end

  # 現在認証されているユーザー
  attr_reader :current_user

  # steep:ignore:start
  # ActiveSupport::Concernのincludedブロック内でrescue_fromを設定
  #
  # 型チェックをスキップする理由:
  # - includedブロックはinclude先のクラスコンテキストで評価される動的なコード
  # - rescue_fromのブロックは実行時にコントローラーインスタンスコンテキストで実行される
  # - Steepは静的解析のため、この動的なコンテキストの切り替えを推論できない
  # - 結果として、render等のコントローラーメソッドが存在しないというエラーが発生する
  #
  # 代替案（名前付きメソッドやlambda）も試したが、同様の問題が発生するため、
  # Railsの慣用的なincludedブロックパターンを使用し、この部分のみ型チェックをスキップ
  included do
    rescue_from AuthenticationError do |exception|
      render json: { error: exception.message }, status: :unauthorized
    end

    rescue_from AuthorizationError do |exception|
      render json: { error: exception.message }, status: :forbidden
    end
  end
  # steep:ignore:end

  def authenticate_request!
    token = extract_token_from_header
    raise AuthenticationError, "認証ヘッダーがありません" if token.blank?

    decoded_payload = decode_token(token)
    user_id = decoded_payload["user_id"]

    @current_user = User.find_by(id: user_id)
    raise AuthenticationError, "ユーザーが見つかりません" unless @current_user
  rescue Infrastructure::JwtDecoder::DecodeError => e
    raise AuthenticationError, "無効なトークンです: #{e.message}"
  rescue Infrastructure::JwtDecoder::ExpiredSignatureError => e
    raise AuthenticationError, "トークンの有効期限が切れています: #{e.message}"
  end

  def authorize_financial_planner!
    unless current_user&.financial_planner?
      raise AuthorizationError, "この操作はファイナンシャルプランナーのみ実行できます"
    end
  end

  private

  def extract_token_from_header
    auth_header = request.headers["Authorization"]
    return nil if auth_header.blank?

    # "Bearer <token>"形式を想定
    auth_header.split(" ").last if auth_header.start_with?("Bearer ")
  end

  def decode_token(token)
    Infrastructure::JwtDecoder.decode(token)
  end
end
