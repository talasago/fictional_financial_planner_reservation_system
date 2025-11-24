# frozen_string_literal: true

# 認証が必要なエンドポイントの共通テスト
# 詳細な認証ロジックのテストは spec/controllers/concerns/authenticatable_spec.rb で実施
# ここでは各エンドポイントが認証を要求することのみ確認
RSpec.shared_examples "requires authentication" do
  context "without authentication token" do
    let(:headers) { {} }

    it "should return 401 unauthorized with error message", :aggregate_failures do
      subject
      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["error"]).to be_present
    end
  end
end
