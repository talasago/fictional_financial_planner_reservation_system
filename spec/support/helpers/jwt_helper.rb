# frozen_string_literal: true

module JwtHelper
  # テスト用のJWT秘密鍵を設定する
  # JWT関連のテストで共通して使用
  def setup_jwt_secret_key
    let(:secret_key) { "test_secret_key" }

    before do
      allow(Rails.application.credentials).to receive(:secret_key_base).and_return(secret_key)
    end
  end
end

RSpec.configure do |config|
  config.extend JwtHelper
end
