# frozen_string_literal: true

FactoryBot.define do
  factory :time_slot do
    association :user, factory: [ :user, :financial_planner ]
    start_time { 1.week.from_now.change(hour: 10, min: 0, sec: 0) }
    reserved { false }

    trait :reserved do
      reserved { true }
    end
  end
end
