FactoryBot.define do
  factory :reader do
    sequence(:full_name) { |number| "Reader #{number}" }
    sequence(:card_number, 100_000, &:to_s)
    sequence(:email) { |number| "reader#{number}@example.org" }
  end
end
