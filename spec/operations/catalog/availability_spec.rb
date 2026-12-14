require_relative "../../rails_helper"

RSpec.describe Catalog::Availability do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "World", available_copies_count: 7) }

  it "reports drift without writing even for a book with no copies", :aggregate_failures do
    message = "availability drift book_id=#{book.id} stored=7 actual=0"
    allow(Rails.logger).to receive(:info)
    expect { described_class.check }.not_to(change { book.reload.attributes })
    expect(Rails.logger).to have_received(:info).with(message)
  end

  def add_copy(serial)
    Catalog::AddCopy.call(book: book, serial_number: serial)
  end

  it "excludes retired and borrowed copies and counts returned copies" do
    reader = FactoryBot.create(:reader)
    Circulation::BorrowCopy.call(copy: add_copy("000001"), reader: reader)
    Circulation::ReturnCopy.call(loan: Circulation::BorrowCopy.call(copy: add_copy("000002"), reader: reader))
    Catalog::RetireCopy.call(copy: add_copy("000003"))
    expect { described_class.reconcile }.to change { book.reload.available_copies_count }.to(1)
  end

  it "repairs empty books once and leaves correct records untouched", :aggregate_failures do
    expect { described_class.reconcile }.to change { book.reload.available_copies_count }.from(7).to(0)
    expect { described_class.reconcile }.not_to(change { book.reload.updated_at })
  end

  it "recounts copies added after the scan" do
    allow(described_class).to receive(:check) do |&repair|
      add_copy("000004")
      repair.call(book)
    end
    expect { described_class.reconcile }.to change { book.reload.available_copies_count }.from(7).to(1)
  end

  it "propagates a failed repair without changing the count", :aggregate_failures do
    allow(described_class).to receive(:check).and_yield(book)
    allow(book).to receive(:update!).and_raise(ActiveRecord::RecordNotSaved)
    expect { described_class.reconcile }.to raise_error(ActiveRecord::RecordNotSaved)
    expect(book.reload.available_copies_count).to eq(7)
  end
end
