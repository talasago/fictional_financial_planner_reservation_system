module UseCases
  module ApplicationServices
    module Reservations
      class GetReservation
        class NotFoundError < StandardError; end

        def self.call(user:, reservation_id:)
          reservation = Reservation.includes(:user, :time_slot).find_by(id: reservation_id)
          # TODO: メッセージがわかりづらい。共通化するべき
          raise NotFoundError, "リソースが見つかりません" unless reservation

          # アクセス権限チェック: 自分の予約、または自分の予約枠に対する予約のみアクセス可能
          accessible = if user.financial_planner?
            reservation.time_slot.user_id == user.id
          else
            reservation.user_id == user.id
          end

          # TODO: メッセージがわかりづらい。共通化するべき
          raise NotFoundError, "リソースが見つかりません" unless accessible

          reservation
        end
      end
    end
  end
end
