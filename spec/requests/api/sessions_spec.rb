# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::Sessions", type: :request do
  describe "POST /api/sessions" do
    setup_jwt_secret_key

    subject { post api_sessions_path, params: params, as: :json }

    let(:params) { { user_id: user_id } }

    context "when logging in with a valid user ID" do
      where(:role, :name, :expected_role) do
        [
          [ :customer, "John Doe", "customer" ],
          [ :financial_planner, "Jane Smith", "financial_planner" ]
        ]
      end

      with_them do
        let!(:user) { create(:user, name: name, role: role) }
        let(:user_id) { user.id }

        it "should return 200 with JWT token and user information", :aggregate_failures do
          subject
          expect(response).to have_http_status(:ok)

          json_response = response.parsed_body
          expect(json_response["user"]["id"]).to eq(user.id)
          expect(json_response["user"]["name"]).to eq(name)
          expect(json_response["user"]["role"]).to eq(expected_role)

          # Verify that the token can be decoded and contains the user_id
          decoded_payload = Infrastructure::JwtDecoder.decode(json_response["token"])
          expect(decoded_payload["user_id"]).to eq(user.id)
        end
      end
    end

    context "when user_id is invalid and user is not found" do
      where(:case_name, :user_id_value) do
        [
          [ "nonexistent user_id", 999999 ],
          [ "non-numeric string", "abc" ],
          [ "negative integer", -1 ],
          [ "decimal number", 1.5 ]
        ]
      end

      with_them do
        let(:params) { { user_id: user_id_value } }

        it "should return 404 with error message", :aggregate_failures do
          subject
          expect(response).to have_http_status(:not_found)

          json_response = response.parsed_body
          expect(json_response["error"]).to include("ユーザーが見つかりません")
        end
      end
    end

    context "when user_id is missing or invalid type" do
      where(:case_name, :params_value) do
        [
          [ "missing user_id", {} ],
          [ "null user_id", { user_id: nil } ],
          [ "empty hash", { user_id: {} } ],
          [ "empty array", { user_id: [] } ]
        ]
      end

      with_them do
        let(:params) { params_value }

        it "should return 400 with error message", :aggregate_failures do
          subject
          expect(response).to have_http_status(:bad_request)

          json_response = response.parsed_body
          expect(json_response["error"]).to eq("ユーザーIDが必要です")
        end
      end
    end
  end
end
