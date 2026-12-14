module Circulation
  class ReturnCopy
    def self.call(loan:)
      copy = loan.book_copy
      book = copy.book
      book.with_lock do
        copy.lock!
        loan.lock!
        next loan if loan.returned_at

        loan.update!(returned_at: Time.current)
        book.update!(available_copies_count: book.available_copies_count + 1)
        loan
      end
    end
  end
end
