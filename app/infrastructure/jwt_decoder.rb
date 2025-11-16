# frozen_string_literal: true

module Infrastructure
  # JWT（JSON Web Token）のエンコード・デコード機能を提供するクラス
  # ステートレス認証のためのトークン生成と検証を担当する
  class JwtDecoder
    # カスタムエラークラス
    class DecodeError < StandardError; end
    class ExpiredSignatureError < StandardError; end

    # トークンの有効期限（デフォルト: 24時間）
    TOKEN_EXPIRATION = 24.hours

    class << self
      def encode(payload)
        payload_with_exp = payload.merge(exp: TOKEN_EXPIRATION.from_now.to_i)
        JWT.encode(payload_with_exp, secret_key, "HS256")
      end

      def decode(token)
        raise DecodeError, "Token cannot be nil or empty" if token.nil? || token.empty?

        decoded = JWT.decode(token, secret_key, true, { algorithm: "HS256" })
        decoded.first
      rescue JWT::ExpiredSignature => e
        raise ExpiredSignatureError, "Token has expired: #{e.message}"
      rescue JWT::DecodeError => e
        raise DecodeError, "Invalid token: #{e.message}"
      end

      private

      def secret_key
        Rails.application.credentials.secret_key_base
      end
    end
  end
end
