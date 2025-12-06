# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::ReservationFlow", type: :request do
  setup_jwt_secret_key

  describe "Integrated flow from time slot creation to reservation completion" do
    let(:fp_user) { create(:user, :financial_planner, name: "山田FP") }
    let(:customer_user) { create(:user, name: "佐藤太郎") }
    let(:fp_token) { Infrastructure::JwtDecoder.encode({ user_id: fp_user.id }) }
    let(:customer_token) { Infrastructure::JwtDecoder.encode({ user_id: customer_user.id }) }
    let(:valid_start_time) { next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0, sec: 0) }

    context "when FP creates time slot and customer books it" do
      it "should successfully complete the reservation flow", :aggregate_failures do
        # FPが予約枠を作成
        post "/api/time_slots",
          params: { time_slot: { start_time: valid_start_time.iso8601 } },
          headers: { "Authorization" => "Bearer #{fp_token}" }

        expect(response).to have_http_status(:created)
        time_slot_id = response.parsed_body["time_slot"]["id"]

        # 一般ユーザーが利用可能な予約枠を検索
        get "/api/time_slots",
          params: { financial_planner_id: fp_user.id, is_reserved: "false" },
          headers: { "Authorization" => "Bearer #{customer_token}" }

        expect(response).to have_http_status(:ok)
        time_slots_response = response.parsed_body["time_slots"]
        expect(time_slots_response.size).to eq(1)
        expect(time_slots_response[0]["id"]).to eq(time_slot_id)

        # 一般ユーザーが予約を作成
        post "/api/reservations",
          params: { time_slot_id: time_slot_id },
          headers: { "Authorization" => "Bearer #{customer_token}" }

        expect(response).to have_http_status(:created)
        expect(response.parsed_body["user_id"]).to eq(customer_user.id)
        expect(response.parsed_body["time_slot_id"]).to eq(time_slot_id)

        # 予約後に予約枠が予約済みになることを検証
        time_slot = TimeSlot.find(time_slot_id)
        expect(time_slot.reserved).to be true

        # 利用可能な予約枠を再検索すると空になる
        get "/api/time_slots",
          params: { financial_planner_id: fp_user.id, is_reserved: "false" },
          headers: { "Authorization" => "Bearer #{customer_token}" }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["time_slots"].size).to eq(0)
      end
    end

    context "when attempting to book an already reserved time slot" do
      it "should reject the reservation with conflict error" do
        # FPが予約枠を作成
        post "/api/time_slots",
          params: { time_slot: { start_time: valid_start_time.iso8601 } },
          headers: { "Authorization" => "Bearer #{fp_token}" }

        expect(response).to have_http_status(:created)
        time_slot_id = response.parsed_body["time_slot"]["id"]

        # 1人目のユーザーが予約を作成
        post "/api/reservations",
          params: { time_slot_id: time_slot_id },
          headers: { "Authorization" => "Bearer #{customer_token}" }

        expect(response).to have_http_status(:created)

        # 2人目のユーザーが同じ枠に予約を試みる
        second_user = create(:user, name: "鈴木花子")
        second_token = Infrastructure::JwtDecoder.encode({ user_id: second_user.id })

        post "/api/reservations",
          params: { time_slot_id: time_slot_id },
          headers: { "Authorization" => "Bearer #{second_token}" }

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body["error"]).to eq("この予約枠は既に予約されています")
      end
    end
  end
end
