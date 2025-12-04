class Reservation < ApplicationRecord
  # カスタム例外
  class TimeSlotNotAvailableError < StandardError; end

  belongs_to :user
  belongs_to :time_slot

  validate :time_slot_must_be_available

  # 明示的ファクトリーメソッド: 予約作成 + 予約枠のreserved更新
  def self.create_with_time_slot!(user, time_slot)
    raise TimeSlotNotAvailableError, "この予約枠は既に予約されています" if time_slot.reserved?

    transaction do
      reservation = create!(user: user, time_slot: time_slot)
      time_slot.update!(reserved: true)
      reservation
    end
  end

  # 明示的削除メソッド: 予約削除 + 予約枠解放
  def destroy_and_release_slot!
    transaction do
      time_slot.update!(reserved: false)
      destroy!
    end
  end

  private

  def time_slot_must_be_available
    return if time_slot.nil?

    if time_slot.reserved?
      errors.add(:time_slot, "この時間帯は既に予約されています。別の時間帯をお選びください")
    end
  end
end
