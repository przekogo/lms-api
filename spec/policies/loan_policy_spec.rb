require_relative "../rails_helper"

RSpec.describe LoanPolicy do
  around { |example| Time.use_zone("Europe/Warsaw") { example.run } }

  it "crosses local midnight into a leap-day deadline", :aggregate_failures do
    expect(described_class.due_on(Time.utc(2024, 1, 29, 22, 59))).to eq(Date.new(2024, 2, 28))
    expect(described_class.due_on(Time.utc(2024, 1, 29, 23))).to eq(Date.new(2024, 2, 29))
  end

  it "counts dates across both DST changes", :aggregate_failures do
    expect(described_class.due_on(Time.utc(2024, 3, 30, 22, 30))).to eq(Date.new(2024, 4, 29))
    expect(described_class.due_on(Time.utc(2024, 10, 25, 22))).to eq(Date.new(2024, 11, 25))
  end

  it "uses the configured zone" do
    Time.use_zone("UTC") do
      expect(described_class.due_on(Time.utc(2024, 1, 29, 23))).to eq(Date.new(2024, 2, 28))
    end
  end
end
