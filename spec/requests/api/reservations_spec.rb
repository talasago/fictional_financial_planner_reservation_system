# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::Reservations", type: :request do
  setup_jwt_secret_key

  let(:customer) { create(:user, role: :customer) }
  let(:fp) { create(:user, :financial_planner) }
  let(:time_slot) { create(:time_slot, user: fp, start_time: next_valid_weekday) }
  let(:customer_token) { Infrastructure::JwtDecoder.encode(user_id: customer.id) }
  let(:fp_token) { Infrastructure::JwtDecoder.encode(user_id: fp.id) }
  let(:headers) { { "Authorization" => "Bearer #{customer_token}" } }
  let(:fp_headers) { { "Authorization" => "Bearer #{fp_token}" } }

  describe "POST /api/reservations" do
    subject(:create_reservation) { post "/api/reservations", params: params, headers: headers }

    let(:params) { { time_slot_id: time_slot.id } }

    it_behaves_like "requires authentication"

    context "when authenticated user creates a reservation for available time slot" do
      it "creates reservation, returns 201, and marks slot as reserved", :aggregate_failures do
        create_reservation

        # レスポンス検証
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to include(
          "id" => be_a(Integer),
          "user_id" => customer.id,
          "time_slot_id" => time_slot.id
        )

        # 副作用の検証
        expect(time_slot.reload.reserved).to be true
      end
    end

    context "when trying to reserve an already reserved slot" do
      let(:another_customer) { create(:user, role: :customer) }
      let(:headers) { { "Authorization" => "Bearer #{Infrastructure::JwtDecoder.encode(user_id: another_customer.id)}" } }

      before do
        create(:reservation, user: customer, time_slot: time_slot)
        time_slot.update!(reserved: true)
      end

      it "returns 409 Conflict" do
        create_reservation

        expect(response).to have_http_status(:conflict)
        expect(response.parsed_body).to include("error")
      end
    end

    context "when trying to reserve a non-existent time slot" do
      let(:params) { { time_slot_id: 99999 } }

      it "returns 404 Not Found" do
        create_reservation

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to include("error")
      end
    end
  end

  describe "GET /api/reservations" do
    subject(:get_reservations) { get "/api/reservations", headers: headers }

    let!(:customer_reservation) { create(:reservation, user: customer) }
    let!(:fp_reservation) { create(:reservation, time_slot: create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 2))) }

    it_behaves_like "requires authentication"

    context "when authenticated as customer" do
      it "returns own reservations with detailed attributes", :aggregate_failures do
        get_reservations

        expect(response).to have_http_status(:ok)
        json = response.parsed_body
        expect(json.size).to eq(1)

        reservation = json.first
        expect(reservation["id"]).to eq(customer_reservation.id)
        expect(reservation["user_id"]).to eq(customer.id)
        expect(reservation["time_slot_id"]).to eq(customer_reservation.time_slot_id)

        # ネストされた time_slot オブジェクトの検証
        expect(reservation["time_slot"]["id"]).to eq(customer_reservation.time_slot_id)
        expect(reservation["time_slot"]["financial_planner_id"]).to be_a(Integer)
        expect(reservation["time_slot"]["start_time"]).to be_a(String)
        expect(reservation["time_slot"]["reserved"]).to be true
      end
    end

    context "when authenticated as financial planner" do
      let(:headers) { fp_headers }

      it "returns reservations for own time slots with detailed attributes", :aggregate_failures do
        get_reservations

        expect(response).to have_http_status(:ok)
        json = response.parsed_body
        expect(json.size).to eq(1)

        reservation = json.first
        expect(reservation["id"]).to eq(fp_reservation.id)
        expect(reservation["user_id"]).to eq(fp_reservation.user_id)
        expect(reservation["time_slot_id"]).to eq(fp_reservation.time_slot_id)

        # ネストされた time_slot オブジェクトの検証（FP所有を確認）
        expect(reservation["time_slot"]["id"]).to be_a(Integer)
        expect(reservation["time_slot"]["financial_planner_id"]).to eq(fp.id)
        expect(reservation["time_slot"]["start_time"]).to be_a(String)
        expect(reservation["time_slot"]["reserved"]).to be true
      end
    end
  end

  describe "GET /api/reservations/:id" do
    subject(:get_reservation) { get "/api/reservations/#{reservation_id}", headers: headers }

    let(:reservation) { create(:reservation, user: customer) }
    let(:reservation_id) { reservation.id }

    it_behaves_like "requires authentication"

    context "when viewing own reservation" do
      it "returns reservation details with nested objects", :aggregate_failures do
        get_reservation

        expect(response).to have_http_status(:ok)
        json = response.parsed_body

        # 基本属性の検証
        expect(json["id"]).to eq(reservation.id)
        expect(json["user_id"]).to eq(customer.id)
        expect(json["time_slot_id"]).to eq(reservation.time_slot_id)

        # ネストされた time_slot オブジェクトの詳細検証
        expect(json["time_slot"]).to be_present
        expect(json["time_slot"]["id"]).to eq(reservation.time_slot_id)
        expect(json["time_slot"]["financial_planner_id"]).to be_a(Integer)
        expect(json["time_slot"]["start_time"]).to be_a(String)
        expect(json["time_slot"]["reserved"]).to be true
      end
    end

    context "when FP views reservation for own time slot" do
      let(:fp_time_slot) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 2)) }
      let(:fp_reservation) { create(:reservation, time_slot: fp_time_slot) }
      let(:reservation_id) { fp_reservation.id }
      let(:headers) { fp_headers }

      it "returns reservation details with nested objects", :aggregate_failures do
        get_reservation

        expect(response).to have_http_status(:ok)
        json = response.parsed_body

        # 基本属性の検証
        expect(json["id"]).to eq(fp_reservation.id)
        expect(json["user_id"]).to eq(fp_reservation.user_id)
        expect(json["time_slot_id"]).to eq(fp_time_slot.id)

        # ネストされた time_slot オブジェクトの詳細検証（FP所有を確認）
        expect(json["time_slot"]["id"]).to eq(fp_time_slot.id)
        expect(json["time_slot"]["financial_planner_id"]).to eq(fp.id)
        expect(json["time_slot"]["start_time"]).to be_a(String)
        expect(json["time_slot"]["reserved"]).to be true
      end
    end

    context "when trying to view other's reservation" do
      let(:other_user) { create(:user, role: :customer) }
      let(:other_reservation) { create(:reservation, user: other_user) }
      let(:reservation_id) { other_reservation.id }

      it "returns 404 Not Found" do
        get_reservation

        expect(response).to have_http_status(:not_found)
      end
    end

    context "when trying to view non-existent reservation" do
      let(:reservation_id) { 99999 }

      it "returns 404 Not Found" do
        get_reservation

        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "GET /api/financial_planners/:fp_id/available_slots" do
    subject(:get_available_slots) { get "/api/financial_planners/#{fp_id}/available_slots", headers: headers }

    let!(:available_slot1) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0), reserved: false) }
    let!(:available_slot2) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 30), reserved: false) }
    let!(:reserved_slot) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 11, min: 0), reserved: true) }
    let(:fp_id) { fp.id }

    it_behaves_like "requires authentication"

    context "when searching available slots for FP" do
      it "returns only unreserved slots in chronological order", :aggregate_failures do
        get_available_slots

        expect(response).to have_http_status(:ok)
        json = response.parsed_body
        expect(json.size).to eq(2)
        expect(json.map { |slot| slot["id"] }).to contain_exactly(available_slot1.id, available_slot2.id)

        # 各スロットの属性検証
        slot = json.first
        expect(slot["id"]).to be_a(Integer)
        expect(slot["financial_planner_id"]).to eq(fp.id)
        expect(slot["start_time"]).to be_a(String)
        expect(slot["reserved"]).to be false
        expect(slot["created_at"]).to be_a(String)
        expect(slot["updated_at"]).to be_a(String)

        # 時系列順の検証
        expect(Time.parse(json.first["start_time"])).to be <= Time.parse(json.second["start_time"])
      end
    end

    context "when searching for non-existent FP" do
      let(:fp_id) { 99999 }

      it "returns 404 Not Found" do
        get_available_slots

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
