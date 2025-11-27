# frozen_string_literal: true

module Api
  class TimeSlotsController < ApplicationController
    def create
      authenticate_request!
      authorize_financial_planner!

      # steep:ignore:start
      # authenticate_request!とauthorize_financial_planner!を呼び出した後、
      # current_userは必ず存在する（nilではない）が、型推論では判別できないため無視
      time_slot = current_user.time_slots.build(time_slot_params)
      # steep:ignore:end

      # review: save失敗時にDB接続エラーがある。それを考えると、valid?を呼び出してからsaveするほうが良さそう。
      if time_slot.save
        # review: postの時にボディを返す必要があるか？201のときにHTTP標準だとボディは任意。
        render json: { time_slot: time_slot_response(time_slot) }, status: :created
      else
        render json: { errors: time_slot.errors.full_messages }, status: :unprocessable_entity
      end
    end

    def index
      authenticate_request!

      time_slots = TimeSlot.all

      if params[:financial_planner_id].present?
        time_slots = time_slots.where(user_id: params[:financial_planner_id])
      end

      if params[:reserved].present?
        time_slots = time_slots.where(reserved: params[:reserved] == "true")
      end

      time_slots = time_slots.order(:start_time)

      render json: { time_slots: time_slots.map { |slot| time_slot_response(slot) } }, status: :ok
    end

    def destroy
      authenticate_request!
      authorize_financial_planner!

      # steep:ignore:start
      # authenticate_request!とauthorize_financial_planner!を呼び出した後、
      # current_userは必ず存在する（nilではない）が、型推論では判別できないため無視
      time_slot = current_user.time_slots.find_by(id: params[:id])
      # steep:ignore:end

      if time_slot.nil?
        render json: { error: "予約枠が見つかりません" }, status: :not_found
        return
      end

      if time_slot.reserved?
        render json: { error: "予約済みの枠は削除できません" }, status: :conflict
        return
      end

      if time_slot.destroy
        head :no_content
      else
        render json: { error: "削除に失敗しました" }, status: :internal_server_error
      end
    end

    private

    def time_slot_params
      params.require(:time_slot).permit(:start_time)
    end

    def time_slot_response(time_slot)
      {
        id: time_slot.id,
        financial_planner_id: time_slot.user_id,
        start_time: time_slot.start_time.iso8601,
        reserved: time_slot.reserved,
        created_at: time_slot.created_at.iso8601,
        updated_at: time_slot.updated_at.iso8601
      }
    end
  end
end
