# frozen_string_literal: true

module UseCases
  module ApplicationServices
    module TimeSlots
      class CreateTimeSlot
        class ValidationError < StandardError
          attr_reader :errors

          def initialize(errors)
            @errors = errors
            super
          end
        end

        def self.call(financial_planner:, start_time:)
          time_slot = TimeSlot.new(user: financial_planner, start_time: start_time)

          if time_slot.save
            time_slot
          else
            raise ValidationError.new(time_slot.errors), time_slot.errors.full_messages.join(", ")
          end
        end
      end
    end
  end
end
