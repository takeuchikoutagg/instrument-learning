FactoryBot.define do
  factory :department do
    sequence(:name) { |n| "診療科#{n}" }
    sequence(:position) { |n| n }
  end

  factory :instrument do
    sequence(:code) { |n| "instrument-#{n}" }
    sequence(:name) { |n| "器具#{n}" }

    transient do
      in_departments { [] }
    end

    after(:create) do |instrument, context|
      instrument.departments = context.in_departments if context.in_departments.any?
    end
  end

  factory :instrument_learning do
    user
    instrument
  end
end
