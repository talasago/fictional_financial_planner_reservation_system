# frozen_string_literal: true

module Api
  class TimeSlotsController < ApplicationController
    def create
      authenticate_request!
      authorize_financial_planner!

      # steep:ignore:start
      # authenticate_request!とauthorize_financial_planner!を呼び出した後、
      # current_userは必ず存在する（nilではない）が、型推論では判別できないため無視
      time_slot = UseCases::ApplicationServices::TimeSlots::CreateTimeSlot.call(
        financial_planner: current_user,
        start_time: time_slot_params[:start_time]
      )
      # steep:ignore:end

      render json: { time_slot: time_slot_response(time_slot) }, status: :created
    rescue UseCases::ApplicationServices::TimeSlots::CreateTimeSlot::ValidationError => e
      render json: { errors: e.errors.messages.values.flatten }, status: :unprocessable_entity
    end

    def index
      authenticate_request!

      time_slots = UseCases::ApplicationServices::TimeSlots::ListTimeSlots.call(
        financial_planner_id: params[:financial_planner_id],
        is_reserved: params[:is_reserved]&.to_boolean
      )

      # 理由：ActiveRecord_Relationにmapメソッドの型定義がないため
      render json: { time_slots: time_slots.map(&method(:time_slot_response)) }, status: :ok # steep:ignore
    end

    def destroy
      authenticate_request!
      authorize_financial_planner!

      # steep:ignore:start
      # authenticate_request!とauthorize_financial_planner!を呼び出した後、
      # current_userは必ず存在する（nilではない）が、型推論では判別できないため無視
      UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot.call(
        financial_planner: current_user,
        time_slot_id: params[:id]
      )
      # steep:ignore:end

      head :no_content
    rescue UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::NotFoundError => e
      render json: { error: e.message }, status: :not_found
    rescue UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::ReservedError => e
      render json: { error: e.message }, status: :conflict
    rescue UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::DeletionError => e
      render json: { error: e.message }, status: :internal_server_error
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
        is_reserved: time_slot.reserved,
        created_at: time_slot.created_at.iso8601,
        updated_at: time_slot.updated_at.iso8601
      }
    end
  end
end
