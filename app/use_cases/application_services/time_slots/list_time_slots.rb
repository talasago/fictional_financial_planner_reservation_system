# frozen_string_literal: true

module UseCases
  module ApplicationServices
    module TimeSlots
      class ListTimeSlots
        def self.call(financial_planner_id: nil, is_reserved: nil)
          scope = TimeSlot.all

          scope = scope.where(user_id: financial_planner_id) if financial_planner_id.present?
          scope = scope.where(reserved: is_reserved) unless is_reserved.nil?

          scope.order(:start_time)
        end
      end
    end
  end
end
