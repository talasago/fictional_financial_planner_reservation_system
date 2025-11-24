# frozen_string_literal: true

require "rails_helper"

RSpec.describe "User Authentication Flow", type: :request do
  setup_jwt_secret_key

  describe "ユーザー登録からログインまでの一連のフロー" do
    context "when a new customer registers and logs in" do
      let(:user_params) { { name: "John Doe", role: "customer" } }

      it "should successfully register, login, and access protected endpoint", :aggregate_failures do
        # 1. ユーザー登録
        post api_users_path, params: { user: user_params }, as: :json
        expect(response).to have_http_status(:created)

        registration_response = response.parsed_body
        user_id = registration_response["id"]
        expect(registration_response["name"]).to eq("John Doe")
        expect(registration_response["role"]).to eq("customer")

        # 2. ログイン（JWTトークン取得）
        post api_sessions_path, params: { user_id: user_id }, as: :json
        expect(response).to have_http_status(:ok)

        login_response = response.parsed_body
        token = login_response["token"]
        expect(token).to be_present
        expect(login_response["user"]["id"]).to eq(user_id)
        expect(login_response["user"]["name"]).to eq("John Doe")
        expect(login_response["user"]["role"]).to eq("customer")

        # 3. トークンを使用して保護されたエンドポイントにアクセス
        get me_api_users_path, headers: { "Authorization" => "Bearer #{token}" }
        expect(response).to have_http_status(:ok)

        profile_response = response.parsed_body
        expect(profile_response["id"]).to eq(user_id)
        expect(profile_response["name"]).to eq("John Doe")
        expect(profile_response["role"]).to eq("customer")
      end
    end

    context "when a new financial planner registers and logs in" do
      let(:user_params) { { name: "Jane Smith", role: "financial_planner" } }

      it "should successfully register, login, and access protected endpoint", :aggregate_failures do
        # 1. ユーザー登録
        post api_users_path, params: { user: user_params }, as: :json
        expect(response).to have_http_status(:created)

        registration_response = response.parsed_body
        user_id = registration_response["id"]
        expect(registration_response["name"]).to eq("Jane Smith")
        expect(registration_response["role"]).to eq("financial_planner")

        # 2. ログイン（JWTトークン取得）
        post api_sessions_path, params: { user_id: user_id }, as: :json
        expect(response).to have_http_status(:ok)

        login_response = response.parsed_body
        token = login_response["token"]
        expect(token).to be_present
        expect(login_response["user"]["id"]).to eq(user_id)
        expect(login_response["user"]["name"]).to eq("Jane Smith")
        expect(login_response["user"]["role"]).to eq("financial_planner")

        # 3. トークンを使用して保護されたエンドポイントにアクセス
        get me_api_users_path, headers: { "Authorization" => "Bearer #{token}" }
        expect(response).to have_http_status(:ok)

        profile_response = response.parsed_body
        expect(profile_response["id"]).to eq(user_id)
        expect(profile_response["name"]).to eq("Jane Smith")
        expect(profile_response["role"]).to eq("financial_planner")
      end
    end

    context "when a customer accesses financial planner list" do
      let!(:fp1) { create(:user, :financial_planner, name: "FP Alice") }
      let!(:fp2) { create(:user, :financial_planner, name: "FP Bob") }

      it "should successfully retrieve financial planner list after login", :aggregate_failures do
        # 1. ユーザー登録
        post api_users_path, params: { user: { name: "Customer Charlie", role: "customer" } }, as: :json
        expect(response).to have_http_status(:created)

        user_id = response.parsed_body["id"]

        # 2. ログイン
        post api_sessions_path, params: { user_id: user_id }, as: :json
        expect(response).to have_http_status(:ok)

        token = response.parsed_body["token"]

        # 3. FP一覧取得
        get financial_planners_api_users_path, headers: { "Authorization" => "Bearer #{token}" }
        expect(response).to have_http_status(:ok)

        fp_list = response.parsed_body
        expect(fp_list).to be_an(Array)
        expect(fp_list.size).to eq(2)

        fp_ids = fp_list.map { |fp| fp["id"] }
        expect(fp_ids).to contain_exactly(fp1.id, fp2.id)
      end
    end
  end
end
