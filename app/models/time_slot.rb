class TimeSlot < ApplicationRecord
  belongs_to :user
  has_one :reservation

  validates :start_time, presence: { message: "を入力してください" }
  validate :user_must_be_financial_planner
  validates_with TimeSlotValidator

  private

  def user_must_be_financial_planner
    return if user.nil?

    errors.add(:user, "は金融プランナーである必要があります") unless user.financial_planner?
  end
end
