# frozen_string_literal: true

module Api
  class ReservationsController < ApplicationController
    class NotFoundError < StandardError; end
    class ConflictError < StandardError; end

    rescue_from NotFoundError, with: :render_not_found
    rescue_from ConflictError, with: :render_conflict
    # HACK: ActiveRecord::RecordNotFoundをDDDやクリーンアーキテクチャの文脈で、コントローラーが知っておくべきなのか？
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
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

      reservations = if current_user.financial_planner? # steep:ignore
        # FPの場合、自分の予約枠に対する予約を取得
        Reservation.joins(:time_slot).where(time_slots: { user_id: current_user.id }).includes(:user, :time_slot) # steep:ignore
      else
        # 一般ユーザーの場合、自分の予約を取得
        Reservation.where(user: current_user).includes(:user, :time_slot)
      end

      # _ignore理由：ActiveRecord_Relationにmapメソッドの型定義がないため
      render json: reservations.map { |r| reservation_response(r) } # steep:ignore
    end

    def show
      authenticate_request!

      # HACK: ユースケース層に移動すべき
      reservation = find_accessible_reservation(params[:id])
      render json: reservation_response(reservation)
    end

    def available_slots
      authenticate_request!

      fp = User.find_by(id: params[:fp_id], role: :financial_planner)
      raise NotFoundError unless fp

      slots = TimeSlot.where(user: fp, reserved: false).order(:start_time)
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

    def find_accessible_reservation(id)
      reservation = Reservation.includes(:user, :time_slot).find_by!(id: id)

      # 自分の予約、または自分の予約枠に対する予約のみアクセス可能
      accessible = if current_user.financial_planner? # steep:ignore
        reservation.time_slot.user_id == current_user.id # steep:ignore
      else
        reservation.user_id == current_user.id # steep:ignore
      end

      raise NotFoundError unless accessible

      reservation
    end

    def render_not_found(exception)
      # TODO: エラーメッセージがわかりにくい
      render json: { error: exception.message.presence || "リソースが見つかりません" }, status: :not_found
    end

    def render_conflict(exception)
      # TODO: エラーメッセージがわかりにくい
      render json: { error: exception.message.presence || "リソースが競合しています" }, status: :conflict
    end
  end
end
