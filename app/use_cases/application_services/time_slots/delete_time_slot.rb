# frozen_string_literal: true

module UseCases
  module ApplicationServices
    module TimeSlots
      class DeleteTimeSlot
        class NotFoundError < StandardError
          def initialize(message = "予約枠が見つかりません")
            super
          end
        end

        class ReservedError < StandardError
          def initialize(message = "予約済みの枠は削除できません")
            super
          end
        end

        class DeletionError < StandardError
          def initialize(message = "削除に失敗しました")
            super
          end
        end

        def self.call(financial_planner:, time_slot_id:)
          time_slot = financial_planner.time_slots.find_by(id: time_slot_id)

          raise NotFoundError if time_slot.nil?
          raise ReservedError if time_slot.reserved?

          raise DeletionError unless time_slot.destroy
        end
      end
    end
  end
end
