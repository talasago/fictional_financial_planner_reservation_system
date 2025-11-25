# frozen_string_literal: true

class TimeSlotValidator < ActiveModel::Validator
  def validate(record)
    return if record.start_time.blank?

    unless Domain::ValueObjects::BusinessHours.valid_time?(record.start_time)
      error_message = Domain::ValueObjects::BusinessHours.build_invalid_time_message(record.start_time)
      record.errors.add(:start_time, error_message)
    end
  end
end
