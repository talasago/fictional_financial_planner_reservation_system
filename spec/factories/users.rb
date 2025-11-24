FactoryBot.define do
  factory :user do
    name { Faker::Name.name }
    role { :customer }

    trait :customer do
      role { :customer }
    end

    trait :financial_planner do
      role { :financial_planner }
    end
  end
end
