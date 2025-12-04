# frozen_string_literal: true

FactoryBot.define do
  factory :reservation do
    association :user, factory: :user, role: :customer
    association :time_slot

    after(:create) do |reservation|
      reservation.time_slot.update!(reserved: true)
    end
  end
end
