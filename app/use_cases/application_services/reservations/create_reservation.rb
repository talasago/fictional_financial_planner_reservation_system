module UseCases
  module ApplicationServices
    module Reservations
      class CreateReservation
        def self.call(user:, time_slot_id:)
          # review: ここでtransaction使って、create_with_time_slot!の中でもtransaction使うのはいいのか？
          ActiveRecord::Base.transaction do
            # 悲観的ロックで予約枠を取得
            time_slot = TimeSlot.lock.find(time_slot_id)

            # 予約を作成し、予約枠を予約済みにマーク
            Reservation.create_with_time_slot!(user, time_slot)
          end
        end
      end
    end
  end
end
