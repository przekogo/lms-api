module Catalog
  class RetireBook
    def self.call(book:)
      book.with_lock do
        next if book.retired_at

        copies = BookCopy.active.where(book: book).order(:id).lock.to_a
        raise BookCopy::Borrowed if Loan.exists?(book_copy: copies, returned_at: nil)

        now = Time.current
        copies.each { |copy| copy.update!(retired_at: now) }
        book.update!(retired_at: now, available_copies_count: 0)
      end
    end
  end
end
