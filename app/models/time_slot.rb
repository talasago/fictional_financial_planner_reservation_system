class TimeSlot < ApplicationRecord
  belongs_to :user
  has_one :reservation

  validates :start_time, presence: { message: "を入力してください" }
  validate :user_must_be_financial_planner
  validate :start_time_must_be_future
  validate :start_time_must_be_valid_business_hours

  private

  def user_must_be_financial_planner
    return if user.nil?

    errors.add(:user, "金融プランナーのみが予約枠を作成できます") unless user.financial_planner?
  end

  def start_time_must_be_future
    # Railsのバリデーションは全て実行されるため、presenceバリデーションが失敗しても
    # このカスタムバリデーションは実行される。nilチェックが必要。
    return if start_time.blank?

    unless Domain::ValueObjects::BusinessHours.future?(start_time)
      error_message = Domain::ValueObjects::BusinessHours.build_past_time_message
      errors.add(:start_time, error_message)
    end
  end

  def start_time_must_be_valid_business_hours
    # Railsのバリデーションは全て実行されるため、presenceバリデーションが失敗しても
    # このカスタムバリデーションは実行される。nilチェックが必要。
    return if start_time.blank?

    unless Domain::ValueObjects::BusinessHours.valid_time?(start_time)
      error_message = Domain::ValueObjects::BusinessHours.build_invalid_time_message(start_time)
      errors.add(:start_time, error_message)
    end
  end
end
