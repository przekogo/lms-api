module Catalog
  class Availability
    def self.check
      available = BookCopy.available.where("book_copies.book_id = books.id")
      Book.select("books.*, (#{available.select('COUNT(*)').to_sql}) AS actual_count").find_each do |book|
        next if book.available_copies_count == book.actual_count

        Rails.logger.info("availability drift book_id=#{book.id} stored=#{book.available_copies_count} " \
                          "actual=#{book.actual_count}")
        yield book if block_given?
      end
    end

    def self.reconcile
      check do |book|
        book.with_lock do
          count = BookCopy.available.where(book: book).count
          book.update!(available_copies_count: count) unless count == book.available_copies_count
        end
      end
    end
  end
end
