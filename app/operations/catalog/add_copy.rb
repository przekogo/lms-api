module Catalog
  class AddCopy
    def self.call(book:, serial_number:)
      book.with_lock do
        raise Book::Retired if book.retired_at

        copy = BookCopy.create!(book: book, serial_number: serial_number)
        book.update!(available_copies_count: book.available_copies_count + 1)
        copy
      end
    end
  end
end
