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

    let(:params) { valid_params }
    let(:valid_params) do
      {
        time_slot: {
          start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0).iso8601
        }
      }
    end

    it_behaves_like "requires authentication"

    context "when user is a financial planner" do
      let(:headers) { { "Authorization" => "Bearer #{fp_token}" } }

      context "when parameters are valid" do
        it "should create a time slot and return 201 with all attributes", :aggregate_failures do
          expect { subject }.to change(TimeSlot, :count).by(1)
          expect(response).to have_http_status(:created)

          json = response.parsed_body
          time_slot = json["time_slot"]

          expect(time_slot["id"]).to be_a(Integer)
          expect(time_slot["financial_planner_id"]).to eq(fp_user.id)
          expect(time_slot["is_reserved"]).to eq(false)

          expect { Time.iso8601(time_slot["start_time"]) }.not_to raise_error
          expect { Time.iso8601(time_slot["created_at"]) }.not_to raise_error
          expect { Time.iso8601(time_slot["updated_at"]) }.not_to raise_error
        end
      end

      context "when parameters are invalid" do
        let(:params) do
          next_sunday = 1.week.from_now.beginning_of_week + 6.days
          {
            time_slot: {
              start_time: next_sunday.change(hour: 10, min: 0).iso8601
            }
          }
        end

        it "should return 422" do
          subject

          expect(response).to have_http_status(:unprocessable_entity)
          json = response.parsed_body
          expect(json["errors"]).to be_present
        end
      end
    end

    it_behaves_like "requires financial planner role"
  end

  describe "GET /api/time_slots" do
    subject { get "/api/time_slots", params: params, headers: headers }

    let(:params) { {} }
    let!(:other_fp) { create(:user, :financial_planner, name: "鈴木FP") }

    let!(:fp_slot1) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }
    let!(:fp_slot2) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 30)) }
    let!(:fp_slot3_reserved) { create(:time_slot, :reserved, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 11, min: 0)) }
    let!(:other_fp_slot1) { create(:time_slot, user: other_fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 14, min: 0)) }
    let!(:other_fp_slot2_reserved) { create(:time_slot, :reserved, user: other_fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 14, min: 30)) }

    it_behaves_like "requires authentication"

    context "when user is authenticated" do
      let(:headers) { { "Authorization" => "Bearer #{customer_token}" } }

      shared_examples "returns time slots with valid structure" do
        it "should return time slots with all required attributes", :aggregate_failures do
          subject

          expect(response).to have_http_status(:ok)
          json = response.parsed_body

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

      context "when no filters are provided" do
        let(:params) { {} }

        it "should return all time slots", :aggregate_failures do
          subject

          expect(response).to have_http_status(:ok)
          json = response.parsed_body
          expect(json["time_slots"].size).to eq(5)
        end

        it_behaves_like "returns time slots with valid structure"
      end

      context "when filtering by financial_planner_id only" do
        let(:params) { { financial_planner_id: fp_user.id } }

        it "should return only slots for specified FP", :aggregate_failures do
          subject

          expect(response).to have_http_status(:ok)
          json = response.parsed_body
          expect(json["time_slots"].size).to eq(3)
          expect(json["time_slots"].all? { |s| s["financial_planner_id"] == fp_user.id }).to be true
        end

        it_behaves_like "returns time slots with valid structure"
      end

      context "when filtering by available only" do
        let(:params) { { is_reserved: false } }

        it "should return only unreserved slots", :aggregate_failures do
          subject

          expect(response).to have_http_status(:ok)
          json = response.parsed_body
          expect(json["time_slots"].size).to eq(3)
          expect(json["time_slots"].all? { |s| s["is_reserved"] == false }).to be true
        end

        it_behaves_like "returns time slots with valid structure"
      end

      context "when filtering by both financial_planner_id and available" do
        let(:params) { { financial_planner_id: fp_user.id, is_reserved: false } }

        it "should return slots matching both conditions", :aggregate_failures do
          subject

          expect(response).to have_http_status(:ok)
          json = response.parsed_body
          expect(json["time_slots"].size).to eq(2)
          expect(json["time_slots"].all? { |s| s["financial_planner_id"] == fp_user.id }).to be true
          expect(json["time_slots"].all? { |s| s["is_reserved"] == false }).to be true
        end

        it_behaves_like "returns time slots with valid structure"
      end

      it "should return time slots ordered by start_time", :aggregate_failures do
        get "/api/time_slots", headers: headers

        expect(response).to have_http_status(:ok)
        json = response.parsed_body

        start_times = json["time_slots"].map { |s| Time.iso8601(s["start_time"]) }
        expect(start_times).to eq(start_times.sort)
      end

      context "edge cases" do
        context "when no time slots exist" do
          before do
            TimeSlot.destroy_all
          end

          it "should return empty array", :aggregate_failures do
            get "/api/time_slots", headers: headers

            expect(response).to have_http_status(:ok)
            json = response.parsed_body
            expect(json["time_slots"]).to eq([])
          end
        end

        context "when filtering with non-existent financial_planner_id" do
          it "should return empty array", :aggregate_failures do
            get "/api/time_slots", params: { financial_planner_id: 999999 }, headers: headers

            expect(response).to have_http_status(:ok)
            json = response.parsed_body
            expect(json["time_slots"]).to eq([])
          end
        end
      end
    end
  end

  describe "DELETE /api/time_slots/:id" do
    subject { delete "/api/time_slots/#{time_slot.id}", headers: headers }

    let(:other_fp) { create(:user, :financial_planner, name: "佐藤FP") }
    let!(:time_slot) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }

    it_behaves_like "requires authentication"

    context "when user is a financial planner" do
      let(:headers) { { "Authorization" => "Bearer #{fp_token}" } }

      context "when time slot is not reserved" do
        let!(:time_slot) { create(:time_slot, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }

        it "should delete the time slot and return 204", :aggregate_failures do
          expect { subject }.to change(TimeSlot, :count).by(-1)
          expect(response).to have_http_status(:no_content)
          expect(TimeSlot.exists?(time_slot.id)).to be false
        end
      end

      context "when time slot is already reserved" do
        let!(:time_slot) { create(:time_slot, :reserved, user: fp_user, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }

        it "should return 409 with error message", :aggregate_failures do
          expect { subject }.not_to change(TimeSlot, :count)
          expect(response).to have_http_status(:conflict)

          json = response.parsed_body
          expect(json["error"]).to eq("予約済みの枠は削除できません")
        end
      end

      context "when time slot belongs to another FP" do
        let!(:time_slot) { create(:time_slot, user: other_fp) }

        it "should return 404 with error message", :aggregate_failures do
          expect { subject }.not_to change(TimeSlot, :count)
          expect(response).to have_http_status(:not_found)

          json = response.parsed_body
          expect(json["error"]).to eq("予約枠が見つかりません")
        end
      end

      context "when time slot does not exist" do
        subject { delete "/api/time_slots/999999", headers: headers }

        let(:headers) { { "Authorization" => "Bearer #{fp_token}" } }

        it "should return 404 with error message", :aggregate_failures do
          expect { subject }.not_to change(TimeSlot, :count)
          expect(response).to have_http_status(:not_found)

          json = response.parsed_body
          expect(json["error"]).to eq("予約枠が見つかりません")
        end
      end
    end

    it_behaves_like "requires financial planner role"
  end
end
