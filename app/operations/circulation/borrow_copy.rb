module Circulation
  class BorrowCopy
    class Unavailable < StandardError; end

    def self.call(copy:, reader:)
      book = copy.book
      book.with_lock do
        copy.lock!
        raise Unavailable if book.retired_at || copy.retired_at || copy.open_loan

        now = Time.current
        loan = Loan.create!(book_copy: copy, reader: reader, borrowed_at: now, due_on: LoanPolicy.due_on(now))
        book.update!(available_copies_count: book.available_copies_count - 1)
        loan
      end
    end
  end
end
