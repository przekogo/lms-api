require_relative "../../rails_helper"

RSpec.describe Catalog::AddCopy do
  self.use_transactional_tests = false

  let(:author) { Author.create!(name: "Concurrent author") }
  let(:book) { Book.create!(author: author, title: "Concurrent title") }

  after do
    BookCopy.where(book: book).destroy_all
    book.destroy!
    author.destroy!
  end

  def add_concurrently(book_id)
    barrier = Concurrent::CyclicBarrier.new(2)
    %w[000001 000002].map do |serial|
      Thread.new do
        Book.connection_pool.with_connection do
          title = Book.find(book_id)
          raise "Barrier timeout" unless barrier.wait(5)

          described_class.call(book: title, serial_number: serial)
        end
      end
    end
  end

  it "counts both concurrent additions", :aggregate_failures do
    add_concurrently(book.id).each(&:value)
    expect(BookCopy.where(book: book).count).to eq(2)
    expect(book.reload.available_copies_count).to eq(2)
  end
end
