class User < ApplicationRecord
  enum :role, { customer: 0, financial_planner: 1 }, default: :customer

  validates :name, presence: { message: "を入力してください" },
                   length: { maximum: 100, message: "は100文字以内で入力してください" }
  validates :role, presence: { message: "を入力してください" }

  has_many :reservations, dependent: :destroy
  has_many :time_slots, dependent: :destroy

  scope :financial_planners, -> { where(role: :financial_planner) }
  scope :customers, -> { where(role: :customer) }
end
