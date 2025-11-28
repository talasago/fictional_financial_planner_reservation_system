# frozen_string_literal: true

RSpec.shared_examples "requires financial planner role" do
  context "when user is a regular customer" do
    let(:customer_user) { create(:user, name: "顧客") }
    let(:customer_token) { "customer_valid_token" }
    let(:headers) { { "Authorization" => "Bearer #{customer_token}" } }

    before do
      jwt_decoder = class_double(Infrastructure::JwtDecoder).as_stubbed_const
      allow(jwt_decoder).to receive(:decode).with(customer_token).and_return({ "user_id" => customer_user.id })
    end

    it "should return 403 forbidden" do
      subject
      expect(response).to have_http_status(:forbidden)
    end
  end
end
