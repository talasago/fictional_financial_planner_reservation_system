# frozen_string_literal: true

require "rails_helper"

RSpec.describe Authenticatable, type: :controller do
  setup_jwt_secret_key

  # テスト用のダミーコントローラーを定義
  controller(ApplicationController) do
    include Authenticatable

    FP_ONLY_TEST_MESSAGE = "FP only action"

    def test_action
      authenticate_request!
      render json: { user_id: current_user.id, role: current_user.role }
    end

    def test_fp_only_action
      authenticate_request!
      authorize_financial_planner!
      render json: { message: FP_ONLY_TEST_MESSAGE }
    end
  end

  before do
    routes.draw do
      get "test_action" => "anonymous#test_action"
      get "test_fp_only_action" => "anonymous#test_fp_only_action"
    end
  end

  let(:user) { create(:user, role: :customer) }
  let(:fp_user) { create(:user, role: :financial_planner) }
  let(:valid_token) { Infrastructure::JwtDecoder.encode(user_id: user.id) }
  let(:fp_valid_token) { Infrastructure::JwtDecoder.encode(user_id: fp_user.id) }

  describe "#authenticate_request!" do
    subject(:perform_action) { get :test_action }

    context "when a valid token is provided" do
      before do
        request.headers["Authorization"] = "Bearer #{valid_token}"
      end

      it "authenticates the user and sets current_user" do
        perform_action

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response["user_id"]).to eq(user.id)
        expect(json_response["role"]).to eq("customer")
      end
    end

    context "when no token is provided" do
      it "returns 401 Unauthorized" do
        perform_action

        expect(response).to have_http_status(:unauthorized)
        json_response = JSON.parse(response.body)
        expect(json_response["error"]).to eq("認証ヘッダーがありません")
      end
    end

    context "when an invalid token is provided" do
      before do
        request.headers["Authorization"] = "Bearer invalid_token"
      end

      it "returns 401 Unauthorized" do
        perform_action

        expect(response).to have_http_status(:unauthorized)
        json_response = JSON.parse(response.body)
        expect(json_response["error"]).to include("無効なトークンです")
      end
    end

    context "when an expired token is provided" do
      before do
        allow(Infrastructure::JwtDecoder).to receive(:decode)
          .and_raise(Infrastructure::JwtDecoder::ExpiredSignatureError, "Token has expired")
        request.headers["Authorization"] = "Bearer #{valid_token}"
      end

      it "returns 401 Unauthorized" do
        perform_action

        expect(response).to have_http_status(:unauthorized)
        json_response = JSON.parse(response.body)
        expect(json_response["error"]).to include("トークンの有効期限が切れています")
      end
    end

    context "when a token with non-existent user ID is provided" do
      let(:invalid_user_token) { Infrastructure::JwtDecoder.encode(user_id: 99999) }

      before do
        request.headers["Authorization"] = "Bearer #{invalid_user_token}"
      end

      it "returns 401 Unauthorized" do
        perform_action

        expect(response).to have_http_status(:unauthorized)
        json_response = JSON.parse(response.body)
        expect(json_response["error"]).to eq("ユーザーが見つかりません")
      end
    end
  end

  describe "#authorize_financial_planner!" do
    subject(:perform_action) { get :test_fp_only_action }

    context "when the authenticated user is a financial planner" do
      before do
        request.headers["Authorization"] = "Bearer #{fp_valid_token}"
      end

      it "allows the action" do
        perform_action

        expect(response).to have_http_status(:ok)
        json_response = JSON.parse(response.body)
        expect(json_response["message"]).to eq(described_class.const_get(:FP_ONLY_TEST_MESSAGE))
      end
    end

    context "when the authenticated user is not a financial planner" do
      before do
        request.headers["Authorization"] = "Bearer #{valid_token}"
      end

      it "returns 403 Forbidden" do
        perform_action

        expect(response).to have_http_status(:forbidden)
        json_response = JSON.parse(response.body)
        expect(json_response["error"]).to eq("この操作はファイナンシャルプランナーのみ実行できます")
      end
    end
  end
end
