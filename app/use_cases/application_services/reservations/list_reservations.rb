module UseCases
  module ApplicationServices
    module Reservations
      class ListReservations
        def self.call(user:)
          if user.financial_planner?
            # FPの場合、自分の予約枠に対する予約を取得
            # TODO: joins所に結合条件を付けたほうが早くなるかも。実行計画とか見たい。
            Reservation.joins(:time_slot)
                       .where(time_slots: { user_id: user.id })
                       .includes(:user, :time_slot) # TODO: includesでいいのかわからん
          else
            # 一般ユーザーの場合、自分の予約を取得
            Reservation.where(user: user)
                       .includes(:user, :time_slot)# TODO: includesでいいのかわからん
          end
        end
      end
    end
  end
end
