module UseCases
  module ApplicationServices
    module TimeSlots
      class ListAvailableSlots
        class NotFoundError < StandardError; end

        def self.call(fp_id:)
          fp = User.find_by(id: fp_id, role: :financial_planner)
          raise NotFoundError, "指定されたファイナンシャルプランナーが見つかりません" unless fp

          TimeSlot.where(user: fp, reserved: false)
                  .order(:start_time)
        end
      end
    end
  end
end
