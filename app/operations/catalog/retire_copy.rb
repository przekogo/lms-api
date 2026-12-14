module Catalog
  class RetireCopy
    def self.call(copy:)
      book = copy.book
      book.with_lock do
        copy.lock!
        next if copy.retired_at
        raise BookCopy::Borrowed if copy.open_loan

        copy.update!(retired_at: Time.current)
        book.update!(available_copies_count: book.available_copies_count - 1)
      end
    end
  end
end
