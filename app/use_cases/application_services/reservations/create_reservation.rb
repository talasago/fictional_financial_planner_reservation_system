module UseCases
  module ApplicationServices
    module Reservations
      class CreateReservation
        class NotFoundError < StandardError; end

        def self.call(user:, time_slot_id:)
          ActiveRecord::Base.transaction do
            # 悲観的ロックで予約枠を取得
            time_slot = TimeSlot.lock.find(time_slot_id)

            # 予約を作成し、予約枠を予約済みにマーク
            Reservation.create_with_time_slot!(user, time_slot)
          end
        rescue ActiveRecord::RecordNotFound
          raise NotFoundError, "指定された予約枠が見つかりません"
        end

        # FIXME: 悲観的ロックの例外処理が必要かも。そうしないと500エラーになりそう
      end
    end
  end
end
