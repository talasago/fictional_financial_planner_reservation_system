# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Api::TimeSlots CRUD Flow", type: :request do
  setup_jwt_secret_key

  describe "CRUD operations by FP user" do
    let(:fp_user) { create(:user, :financial_planner) }
    let(:fp_token) { Infrastructure::JwtDecoder.encode(user_id: fp_user.id) }
    let(:auth_headers) { { "Authorization" => "Bearer #{fp_token}" } }

    let(:valid_start_time) { next_valid_weekday(weeks_ahead: 2, hour: 10, min: 0, sec: 0) }
    let(:time_slot_params) { { time_slot: { start_time: valid_start_time } } }

    it "should successfully create, retrieve, and delete time slots" do
      # 1. FPユーザーでログイン（トークン取得は事前条件として準備済み）
      expect(fp_user).to be_financial_planner
      expect(fp_token).to be_present

      # 2. 予約枠を作成（POST /api/time_slots）
      post "/api/time_slots", params: time_slot_params, headers: auth_headers, as: :json

      expect(response).to have_http_status(:created)
      response_body = JSON.parse(response.body)
      created_time_slot = response_body["time_slot"]
      created_time_slot_id = created_time_slot["id"]
      expect(created_time_slot_id).to be_present

      # 3. 予約枠一覧を取得（GET /api/time_slots）し、作成した枠が含まれることを検証
      get "/api/time_slots", headers: auth_headers

      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)
      time_slots = response_body["time_slots"]

      created_slot = time_slots.find { |slot| slot["id"] == created_time_slot_id }
      expect(created_slot["is_reserved"]).to eq(false)

      # 4. 予約枠を削除（DELETE /api/time_slots/:id）
      delete "/api/time_slots/#{created_time_slot_id}", headers: auth_headers

      expect(response).to have_http_status(:no_content)

      # 5. 削除後に一覧から消えていることを検証
      get "/api/time_slots", headers: auth_headers

      expect(response).to have_http_status(:ok)
      response_body = JSON.parse(response.body)
      time_slots_after_delete = response_body["time_slots"]
      deleted_slot = time_slots_after_delete.find { |slot| slot["id"] == created_time_slot_id }
      expect(deleted_slot).to be_nil
    end

    context "when time slot is reserved" do
      let!(:time_slot) { create(:time_slot, user: fp_user, start_time: valid_start_time) }

      it "should not allow deletion and return conflict error" do
        # 予約枠を予約済みにする（reservationモデルはフェーズ3で実装）
        time_slot.update!(reserved: true)

        # 予約済み枠の削除を試行
        delete "/api/time_slots/#{time_slot.id}", headers: auth_headers

        expect(response).to have_http_status(:conflict)
        error_response = JSON.parse(response.body)
        expect(error_response["error"]).to eq("予約済みの枠は削除できません")

        # 削除されていないことを確認
        get "/api/time_slots", headers: auth_headers
        expect(response).to have_http_status(:ok)
        response_body = JSON.parse(response.body)
        time_slots = response_body["time_slots"]
        expect(time_slots.find { |slot| slot["id"] == time_slot.id }).to be_present
      end
    end
  end
end
