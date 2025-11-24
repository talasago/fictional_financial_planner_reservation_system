class User < ApplicationRecord
  enum :role, { customer: 0, financial_planner: 1 }, default: :customer

  validates :name, presence: true, length: { maximum: 100 }
  validates :role, presence: true

  has_many :reservations, dependent: :destroy
  has_many :time_slots, dependent: :destroy

  scope :financial_planners, -> { where(role: :financial_planner) }
  scope :customers, -> { where(role: :customer) }
end
