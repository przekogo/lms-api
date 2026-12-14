require_relative "../rails_helper"

RSpec.describe Reader do
  let(:seeds) { Rails.root.join("db/demo.rb") }

  it "preserves leading zeros and normalizes email" do
    reader = FactoryBot.create(:reader, card_number: "000045", email: " Ada@Example.org\t")
    expect(reader.reload).to have_attributes(card_number: "000045", email: "ada@example.org")
  end

  [123_456, "12345", "1234567", "12345X", nil].each do |card|
    it "rejects card #{card.inspect}" do
      expect(FactoryBot.build(:reader, card_number: card)).not_to be_valid
    end
  end

  %i[full_name email].each do |field|
    it "requires #{field}" do
      expect(FactoryBot.build(:reader, field => " \t")).not_to be_valid
    end
  end

  it "rejects normalized duplicate emails" do
    reader = FactoryBot.create(:reader)
    expect(FactoryBot.build(:reader, email: " #{reader.email.upcase} ")).not_to be_valid
  end

  it "enforces card format in PostgreSQL" do
    reader = FactoryBot.build(:reader, card_number: "12345X")
    expect { reader.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /readers_card_format/)
  end

  it "enforces unique cards in PostgreSQL" do
    reader = FactoryBot.create(:reader)
    duplicate = FactoryBot.build(:reader, card_number: reader.card_number)
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "enforces case-insensitive email uniqueness without Rails normalization" do
    FactoryBot.create(:reader, email: "ada@example.org")
    FactoryBot.create(:reader, card_number: "000045")
    sql = "UPDATE readers SET email = 'ADA@example.org' WHERE card_number = '000045'"
    expect { described_class.connection_pool.with_connection { |connection| connection.execute(sql) } }
      .to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "seeds stable demo cards without overwriting edits" do
    load seeds
    described_class.find_by!(card_number: "000001").update!(full_name: "Edited")
    load seeds
    expect(described_class.order(:card_number).pluck(:card_number, :full_name))
      .to eq([["000001", "Edited"], ["000002", "Jan Kowalski"]])
  end

  it "rolls back the entire demo on a late failure", :aggregate_failures do
    allow(Circulation::BorrowCopy).to receive(:call).and_raise(ActiveRecord::RecordInvalid)
    expect { load seeds }.to raise_error(ActiveRecord::RecordInvalid)
    expect([described_class, Author, Book, BookCopy, Loan].map(&:count)).to eq([0, 0, 0, 0, 0])
  end

  it "preserves catalog changes on reseed" do
    load seeds
    Book.find_by!(title: "Eden").update!(title: "Edited")
    load seeds
    expect(Book.order(:id).pluck(:title)).to eq(["Edited", "Solaris", "A Wizard of Earthsea"])
  end
end
