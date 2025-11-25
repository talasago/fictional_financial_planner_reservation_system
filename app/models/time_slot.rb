class TimeSlot < ApplicationRecord
  belongs_to :user
  has_one :reservation

  validates_with TimeSlotValidator
end
