require_relative "../../rails_helper"

RSpec.describe Circulation::BorrowCopy do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "World") }
  let(:copy) { Catalog::AddCopy.call(book: book, serial_number: "000001") }
  let(:reader) { FactoryBot.create(:reader) }

  def borrow
    described_class.call(copy: copy, reader: reader)
  end

  it "rechecks cached availability under lock" do
    copy.open_loan
    described_class.call(copy: BookCopy.find(copy.id), reader: reader)
    expect { borrow }.to raise_error(described_class::Unavailable)
  end

  it "rolls back the loan if the count cannot be updated", :aggregate_failures do
    copy.book.update!(available_copies_count: 0)
    expect { borrow }.to raise_error(ActiveRecord::ActiveRecordError)
    expect(Loan.count).to eq(0)
  end

  it "enforces one open loan in PostgreSQL but permits history" do
    loan = borrow
    loan.update!(returned_at: Time.current)
    duplicate = loan.dup
    duplicate.update!(returned_at: nil)
    expect { duplicate.dup.save! }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
