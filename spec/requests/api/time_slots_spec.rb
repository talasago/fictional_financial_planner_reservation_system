# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::TimeSlots", type: :request do
  let(:fp_user) { create(:user, :financial_planner, name: "田中FP") }
  let(:customer_user) { create(:user, name: "山田太郎") }
  let(:jwt_decoder) { class_double(Infrastructure::JwtDecoder).as_stubbed_const }
  let(:fp_token) { "fp_valid_token" }
  let(:customer_token) { "customer_valid_token" }

  before do
    allow(jwt_decoder).to receive(:decode).with(fp_token).and_return({ "user_id" => fp_user.id })
    allow(jwt_decoder).to receive(:decode).with(customer_token).and_return({ "user_id" => customer_user.id })
  end

  describe "POST /api/time_slots" do
    subject { post "/api/time_slots", params: params, headers: headers, as: :json }

    let(:params) do
      {
        time_slot: {
          start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0).iso8601
        }
      }
    end

    it_behaves_like "requires authentication"
    it_behaves_like "requires financial planner role"

    context "when user is a financial planner" do
      let(:headers) { { "Authorization" => "Bearer #{fp_token}" } }

      it "should return 201 with correct response structure", :aggregate_failures do
        subject

        expect(response).to have_http_status(:created)

        json = response.parsed_body
        time_slot = json["time_slot"]

        expect(time_slot["id"]).to be_a(Integer)
        expect(time_slot["financial_planner_id"]).to be_a(Integer)
        expect(time_slot["is_reserved"]).to be_in([ true, false ])
        expect { Time.iso8601(time_slot["start_time"]) }.not_to raise_error
        expect { Time.iso8601(time_slot["created_at"]) }.not_to raise_error
        expect { Time.iso8601(time_slot["updated_at"]) }.not_to raise_error
      end

      it "should return 422 when validation fails" do
        post "/api/time_slots", params: { time_slot: { start_time: nil } }, headers: headers, as: :json

        expect(response).to have_http_status(:unprocessable_entity)
        expect(response.parsed_body["errors"]).to be_present
      end
    end
  end

  describe "GET /api/time_slots" do
    subject { get "/api/time_slots", params: params, headers: headers }

    let(:params) { {} }
    let(:headers) { { "Authorization" => "Bearer #{customer_token}" } }
    let!(:time_slot) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }

    it_behaves_like "requires authentication"

    context "when user is authenticated" do
      it "should return 200 with correct response structure", :aggregate_failures do
        subject

        expect(response).to have_http_status(:ok)
        json = response.parsed_body

        expect(json["time_slots"]).to be_an(Array)
        json["time_slots"].each do |slot|
          expect(slot["id"]).to be_a(Integer)
          expect(slot["financial_planner_id"]).to be_a(Integer)
          expect(slot["start_time"]).to be_a(String)
          expect(slot["is_reserved"]).to be_in([ true, false ])
          expect(slot["created_at"]).to be_a(String)
          expect(slot["updated_at"]).to be_a(String)
        end
      end
    end
  end

  describe "DELETE /api/time_slots/:id" do
    subject { delete "/api/time_slots/#{time_slot.id}", headers: headers }

    let(:other_fp) { create(:user, :financial_planner, name: "佐藤FP") }
    let!(:time_slot) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }

    it_behaves_like "requires authentication"
    it_behaves_like "requires financial planner role"

    context "when user is a financial planner" do
      let(:headers) { { "Authorization" => "Bearer #{fp_token}" } }

      it "should successfully delete unreserved time slot and return 204" do
        subject

        expect(response).to have_http_status(:no_content)
      end

      it "should return 409 when time slot is reserved" do
        time_slot.update!(reserved: true)
        subject

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body["error"]).to be_present
      end

      it "should return 404 when time slot does not exist" do
        delete "/api/time_slots/999999", headers: headers

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body["error"]).to be_present
      end
    end
  end
end
