module Catalog
  class CreateBook
    class AlreadyExists < StandardError; end

    def self.call(author:, title:, serial_number: nil)
      Book.transaction(requires_new: true) do
        book = insert_book(author, title)
        AddCopy.call(book: book, serial_number: serial_number) if serial_number
        book
      end
    rescue AlreadyExists
      raise Book::Retired if existing_book(author, title).retired_at

      raise
    end

    def self.existing_book(author, title)
      Book.where(author: author).find_by!(<<~SQL.squish, title)
        lower(btrim(regexp_replace(title, '[[:space:]]+', ' ', 'g'))) =
        lower(btrim(regexp_replace(?, '[[:space:]]+', ' ', 'g')))
      SQL
    end
    private_class_method :existing_book

    def self.insert_book(author, title)
      Book.create!(author: author, title: title)
    rescue ActiveRecord::RecordNotUnique
      raise AlreadyExists
    end
    private_class_method :insert_book
  end
end
