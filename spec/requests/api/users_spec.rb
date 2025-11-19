# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::Users", type: :request do
  describe "POST /api/users" do
    subject { post api_users_path, params: params, as: :json }

    let(:params) { { user: user_params } }

    context "when creating a customer user with valid parameters" do
      let(:user_params) { { name: "John Doe", role: "customer" } }

      it "should create a new user and return 201 with correct attributes", :aggregate_failures do
        expect { subject }.to change(User, :count).by(1)
        expect(response).to have_http_status(:created)

        json_response = response.parsed_body
        expect(json_response["id"]).to be_present
        expect(json_response["name"]).to eq("John Doe")
        expect(json_response["role"]).to eq("customer")
      end
    end

    context "when creating a financial planner user with valid parameters" do
      let(:user_params) { { name: "Jane Smith", role: "financial_planner" } }

      it "should create a new financial planner and return 201 with correct attributes", :aggregate_failures do
        expect { subject }.to change(User.financial_planners, :count).by(1)
        expect(response).to have_http_status(:created)

        json_response = response.parsed_body
        expect(json_response["id"]).to be_present
        expect(json_response["name"]).to eq("Jane Smith")
        expect(json_response["role"]).to eq("financial_planner")
      end
    end

    context "when role is missing" do
      let(:user_params) { { name: "John Doe" } }

      it "should create a user with default customer role", :aggregate_failures do
        expect { subject }.to change(User.customers, :count).by(1)
        expect(response).to have_http_status(:created)

        json_response = response.parsed_body
        expect(json_response["role"]).to eq("customer")
      end
    end

    context "when validation fails" do
      where(:case_name, :user_params_value, :error_field, :error_message) do
        [
          [ "name is missing", { role: "customer" }, "name", "can't be blank" ],
          [ "name is empty", { name: "", role: "customer" }, "name", "can't be blank" ],
          [ "role is invalid", { name: "John Doe", role: "invalid_role" }, "role", "'invalid_role' is not a valid role" ]
        ]
      end

      with_them do
        let(:user_params) { user_params_value }

        it "should not create a user and return validation error", :aggregate_failures do
          expect { subject }.not_to change(User, :count)
          expect(response).to have_http_status(:unprocessable_entity)

          json_response = response.parsed_body
          expect(json_response["errors"]).to be_present
          expect(json_response["errors"][error_field]).to include(error_message)
        end
      end
    end

    context "when user parameters are completely missing" do
      let(:params) { {} }

      it "should not create a user and return 400 Bad Request", :aggregate_failures do
        expect { subject }.not_to change(User, :count)
        expect(response).to have_http_status(:bad_request)
      end
    end
  end
end
