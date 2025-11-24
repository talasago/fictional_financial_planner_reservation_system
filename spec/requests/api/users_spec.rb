# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::Users", type: :request do
  setup_jwt_secret_key

  describe "POST /api/users" do
    subject { post api_users_path, params: params, as: :json }

    let(:params) { { user: user_params } }

    context "with valid parameters" do
      where(:case_name, :name, :role, :expected_name, :expected_role) do
        [
          [ "customer with string name", "John Doe", "customer", "John Doe", "customer" ],
          [ "financial_planner with string name", "Jane Smith", "financial_planner", "Jane Smith", "financial_planner" ],
          [ "customer with number name", 123, "customer", "123", "customer" ]
        ]
      end

      with_them do
        let(:user_params) { { name: name, role: role } }

        it "should create a new user and return 201 with correct attributes", :aggregate_failures do
          expect { subject }.to change(User, :count).by(1)
          expect(response).to have_http_status(:created)

          json_response = response.parsed_body
          expect(json_response["id"]).to be_a(Integer)
          expect(json_response["name"]).to eq(expected_name)
          expect(json_response["role"]).to eq(expected_role)
        end
      end
    end

    context "with default role" do
      where(:case_name, :user_params_value) do
        [
          [ "role is missing", { name: "John Doe" } ],
          [ "role is array", { name: "John Doe", role: [] } ],
          [ "role is hash", { name: "John Doe", role: {} } ]
        ]
      end

      with_them do
        let(:user_params) { user_params_value }

        it "should create a user with default customer role", :aggregate_failures do
          expect { subject }.to change(User.customers, :count).by(1)
          expect(response).to have_http_status(:created)

          json_response = response.parsed_body
          expect(json_response["role"]).to eq("customer")
        end
      end
    end

    context "with invalid name" do
      where(:case_name, :user_params_value, :expected_status, :error_message) do
        [
          [ "missing", { role: "customer" }, :unprocessable_entity, "can't be blank" ],
          [ "empty string", { name: "", role: "customer" }, :unprocessable_entity, "can't be blank" ],
          [ "array", { name: [], role: "customer" }, :unprocessable_entity, "can't be blank" ],
          [ "hash", { name: {}, role: "customer" }, :unprocessable_entity, "can't be blank" ],
          [ "null", { name: nil, role: "customer" }, :unprocessable_entity, "can't be blank" ]
        ]
      end

      with_them do
        let(:user_params) { user_params_value }

        it "should not create a user and return validation error", :aggregate_failures do
          expect { subject }.not_to change(User, :count)
          expect(response).to have_http_status(expected_status)

          json_response = response.parsed_body
          expect(json_response["errors"]["name"]).to include(error_message)
        end
      end
    end

    context "with invalid role" do
      where(:case_name, :user_params_value, :expected_status, :error_message) do
        [
          [ "invalid string", { name: "John Doe", role: "invalid_role" }, :unprocessable_entity, "'invalid_role' is not a valid role" ],
          [ "empty string", { name: "John Doe", role: "" }, :unprocessable_entity, "can't be blank" ],
          [ "null", { name: "John Doe", role: nil }, :unprocessable_entity, "can't be blank" ],
          [ "number", { name: "John Doe", role: 123 }, :unprocessable_entity, "'123' is not a valid role" ]
        ]
      end

      with_them do
        let(:user_params) { user_params_value }

        it "should not create a user and return validation error", :aggregate_failures do
          expect { subject }.not_to change(User, :count)
          expect(response).to have_http_status(expected_status)

          json_response = response.parsed_body
          expect(json_response["errors"]["role"]).to include(error_message)
        end
      end
    end

    context "with invalid user parameter structure" do
      where(:case_name, :params_value) do
        [
          [ "missing", {} ],
          [ "null", { user: nil } ]
        ]
      end

      with_them do
        let(:params) { params_value }

        it "should not create a user and return 400 Bad Request", :aggregate_failures do
          expect { subject }.not_to change(User, :count)
          expect(response).to have_http_status(:bad_request)
        end
      end
    end
  end

  describe "GET /api/users/me" do
    subject { get me_api_users_path, headers: headers }

    let(:user) { create(:user, :customer) }
    let(:test_user) { user }

    context "with valid authentication token" do
      where(:case_name, :role_trait, :expected_role) do
        [
          [ "customer user", :customer, "customer" ],
          [ "financial planner user", :financial_planner, "financial_planner" ]
        ]
      end

      with_them do
        let(:test_user) { create(:user, role_trait) }
        let(:token) { Infrastructure::JwtDecoder.encode(user_id: test_user.id) }
        let(:headers) { { "Authorization" => "Bearer #{token}" } }

        it "should return user profile with 200", :aggregate_failures do
          subject
          expect(response).to have_http_status(:ok)

          json_response = response.parsed_body
          expect(json_response["id"]).to eq(test_user.id)
          expect(json_response["name"]).to eq(test_user.name)
          expect(json_response["role"]).to eq(expected_role)
        end
      end
    end

    it_behaves_like "requires authentication"
  end

  describe "GET /api/users/financial_planners" do
    subject { get financial_planners_api_users_path, headers: headers }

    let(:user) { create(:user, :customer) }
    let(:test_user) { user }
    let(:token) { Infrastructure::JwtDecoder.encode(user_id: user.id) }
    let(:headers) { { "Authorization" => "Bearer #{token}" } }

    context "with valid authentication token" do
      let!(:fp1) { create(:user, :financial_planner, name: "FP Alice") }
      let!(:fp2) { create(:user, :financial_planner, name: "FP Bob") }
      let!(:customer) { create(:user, :customer, name: "Customer Charlie") }

      it "should return only financial planners with 200", :aggregate_failures do
        subject
        expect(response).to have_http_status(:ok)

        json_response = response.parsed_body
        expect(json_response).to be_an(Array)
        expect(json_response.size).to eq(2)

        fp_ids = []
        json_response.each do |fp|
          fp_ids << fp["id"]
          expect(fp["role"]).to eq("financial_planner")
        end
        expect(fp_ids).to contain_exactly(fp1.id, fp2.id)
        expect(fp_ids).not_to include(customer.id)
      end
    end

    context "when no financial planners exist" do
      it "should return empty array with 200", :aggregate_failures do
        subject
        expect(response).to have_http_status(:ok)

        json_response = response.parsed_body
        expect(json_response).to be_an(Array)
        expect(json_response).to be_empty
      end
    end

    it_behaves_like "requires authentication"
  end
end
