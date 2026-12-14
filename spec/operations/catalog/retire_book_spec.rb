require_relative "../../rails_helper"

RSpec.describe Catalog::RetireBook do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "World") }

  it "rolls back all copy updates when the title write fails", :aggregate_failures do
    %w[000001 000002].each { |serial| Catalog::AddCopy.call(book: book, serial_number: serial) }
    allow(book).to receive(:update!).and_raise(ActiveRecord::RecordNotSaved)
    expect { described_class.call(book: book) }.to raise_error(ActiveRecord::RecordNotSaved)
    expect(BookCopy.active.where(book: book).count).to eq(2)
    expect(book.reload.available_copies_count).to eq(2)
  end
end
