# frozen_string_literal: true

module Api
  class ReservationsController < ApplicationController
    rescue_from UseCases::ApplicationServices::Reservations::GetReservation::NotFoundError, with: :render_not_found
    rescue_from UseCases::ApplicationServices::TimeSlots::ListAvailableSlots::NotFoundError, with: :render_not_found
    rescue_from UseCases::ApplicationServices::Reservations::CreateReservation::NotFoundError, with: :render_not_found
    rescue_from Reservation::TimeSlotNotAvailableError, with: :render_conflict

    def create
      authenticate_request!

      reservation = UseCases::ApplicationServices::Reservations::CreateReservation.call(
        user: current_user, # steep:ignore
        time_slot_id: params[:time_slot_id]
      )

      render json: reservation_response(reservation), status: :created
    end

    def index
      authenticate_request!

      reservations = UseCases::ApplicationServices::Reservations::ListReservations.call(
        user: current_user # steep:ignore
      )

      # _ignore理由：ActiveRecord_Relationにmapメソッドの型定義がないため
      render json: reservations.map { |r| reservation_response(r) } # steep:ignore
    end

    def show
      authenticate_request!

      reservation = UseCases::ApplicationServices::Reservations::GetReservation.call(
        user: current_user, # steep:ignore
        reservation_id: params[:id]
      )
      render json: reservation_response(reservation)
    end

    def available_slots
      authenticate_request!

      slots = UseCases::ApplicationServices::TimeSlots::ListAvailableSlots.call(
        fp_id: params[:fp_id]
      )
      # _ignore理由：ActiveRecord_Relationにmapメソッドの型定義がないため
      render json: slots.map { |slot| time_slot_nested_response(slot) } # steep:ignore
    end

    private

    def reservation_response(reservation)
      {
        id: reservation.id,
        user_id: reservation.user_id,
        time_slot_id: reservation.time_slot_id,
        time_slot: time_slot_nested_response(reservation.time_slot),
        created_at: reservation.created_at,
        updated_at: reservation.updated_at
      }
    end

    def time_slot_nested_response(time_slot)
      {
        id: time_slot.id,
        financial_planner_id: time_slot.user_id,
        start_time: time_slot.start_time,
        reserved: time_slot.reserved,
        created_at: time_slot.created_at,
        updated_at: time_slot.updated_at
      }
    end

    def render_not_found(exception)
      render json: { error: exception.message }, status: :not_found
    end

    def render_conflict(exception)
      render json: { error: exception.message.presence }, status: :conflict
    end
  end
end
