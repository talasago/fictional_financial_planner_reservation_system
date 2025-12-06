# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::ReservationCrudFlow", type: :request do
  setup_jwt_secret_key

  describe "Reservation CRUD operations flow" do
    let(:fp_user) { create(:user, :financial_planner, name: "田中FP") }
    let(:customer_user) { create(:user, name: "鈴木一郎") }
    let(:fp_token) { Infrastructure::JwtDecoder.encode({ user_id: fp_user.id }) }
    let(:customer_token) { Infrastructure::JwtDecoder.encode({ user_id: customer_user.id }) }
    let(:valid_start_time) { next_valid_weekday(weeks_ahead: 1, hour: 14, min: 0, sec: 0) }

    it "should successfully create, list, and view reservations", :aggregate_failures do
      # FPユーザーが予約枠を作成（POST /api/time_slots）
      post "/api/time_slots",
        params: { time_slot: { start_time: valid_start_time.iso8601 } },
        headers: { "Authorization" => "Bearer #{fp_token}" }

      expect(response).to have_http_status(:created)
      time_slot_id = response.parsed_body["time_slot"]["id"]

      # 一般ユーザーが予約枠一覧を取得（GET /api/time_slots）
      get "/api/time_slots",
        params: { financial_planner_id: fp_user.id, is_reserved: "false" },
        headers: { "Authorization" => "Bearer #{customer_token}" }

      expect(response).to have_http_status(:ok)
      time_slots = response.parsed_body["time_slots"]
      expect(time_slots.size).to eq(1)
      expect(time_slots[0]["id"]).to eq(time_slot_id)

      # 一般ユーザーが予約を作成（POST /api/reservations）
      post "/api/reservations",
        params: { time_slot_id: time_slot_id },
        headers: { "Authorization" => "Bearer #{customer_token}" }

      expect(response).to have_http_status(:created)
      reservation_id = response.parsed_body["id"]
      expect(response.parsed_body["user_id"]).to eq(customer_user.id)
      expect(response.parsed_body["time_slot_id"]).to eq(time_slot_id)

      # 一般ユーザーが予約一覧を取得（GET /api/reservations）し、作成した予約が含まれることを検証
      get "/api/reservations",
        headers: { "Authorization" => "Bearer #{customer_token}" }

      expect(response).to have_http_status(:ok)
      reservations = response.parsed_body
      expect(reservations).to be_an(Array)
      expect(reservations.size).to eq(1)
      expect(reservations[0]["id"]).to eq(reservation_id)
      expect(reservations[0]["user_id"]).to eq(customer_user.id)
      expect(reservations[0]["time_slot"]["id"]).to eq(time_slot_id)

      # 予約詳細を取得（GET /api/reservations/:id）
      get "/api/reservations/#{reservation_id}",
        headers: { "Authorization" => "Bearer #{customer_token}" }

      expect(response).to have_http_status(:ok)
      reservation_detail = response.parsed_body
      expect(reservation_detail["id"]).to eq(reservation_id)
      expect(reservation_detail["user_id"]).to eq(customer_user.id)
      expect(reservation_detail["time_slot"]["id"]).to eq(time_slot_id)
      expect(reservation_detail["time_slot"]["financial_planner_id"]).to eq(fp_user.id)

      # FPユーザーが自分の予約一覧を取得
      get "/api/reservations",
        headers: { "Authorization" => "Bearer #{fp_token}" }

      expect(response).to have_http_status(:ok)
      fp_reservations = response.parsed_body
      expect(fp_reservations).to be_an(Array)
      expect(fp_reservations.size).to eq(1)
      expect(fp_reservations[0]["id"]).to eq(reservation_id)
      expect(fp_reservations[0]["time_slot"]["financial_planner_id"]).to eq(fp_user.id)
      expect(fp_reservations[0]["user_id"]).to eq(customer_user.id)
    end
  end
end
