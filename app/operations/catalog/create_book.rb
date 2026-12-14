module Catalog
  class CreateBook
    class AlreadyExists < StandardError; end

    def self.call(author:, title:, serial_number: nil)
      Book.transaction(requires_new: true) do
        book = insert_book(author, title)
        AddCopy.call(book: book, serial_number: serial_number) if serial_number
        book
      end
    end

    def self.insert_book(author, title)
      Book.create!(author: author, title: title)
    rescue ActiveRecord::RecordNotUnique
      raise AlreadyExists
    end
    private_class_method :insert_book
  end
end
