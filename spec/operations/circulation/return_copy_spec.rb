require_relative "../../rails_helper"

RSpec.describe Circulation::ReturnCopy do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "World") }
  let(:copy) { Catalog::AddCopy.call(book: book, serial_number: "000001") }
  let(:loan) { Circulation::BorrowCopy.call(copy: copy, reader: FactoryBot.create(:reader)) }

  it "rechecks stale loans under lock", :aggregate_failures do
    stale = Loan.find(loan.id)
    described_class.call(loan: loan)
    expect(described_class.call(loan: stale).returned_at).to eq(loan.returned_at)
    expect(book.reload.available_copies_count).to eq(1)
  end

  it "rejects returns before borrowing in PostgreSQL" do
    sql = "UPDATE loans SET returned_at = borrowed_at - interval '1 second' WHERE id = #{loan.id}"
    expect { Loan.connection.execute(sql) }
      .to raise_error(ActiveRecord::StatementInvalid, /loans_return_order/)
  end
end
