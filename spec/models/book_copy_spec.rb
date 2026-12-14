require_relative "../rails_helper"

RSpec.describe BookCopy do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "Book") }

  it "rejects integers before Rails casts them" do
    expect(described_class.new(book: book, serial_number: 123_456)).not_to be_valid
  end

  it "enforces format in SQL" do
    copy = described_class.new(book: book, serial_number: "12345X")
    expect { copy.save!(validate: false) }.to raise_error(ActiveRecord::StatementInvalid, /book_copies_serial_format/)
  end

  it "enforces uniqueness in SQL" do
    copy = described_class.create!(book: book, serial_number: "123456")
    expect { copy.dup.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
