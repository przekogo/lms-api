class CreateBookCopies < ActiveRecord::Migration[8.1]
  def change
    create_table :book_copies do |table|
      table.references :book, null: false, foreign_key: true
      table.text :serial_number, null: false, index: { unique: true }
      table.timestamps
      table.check_constraint "serial_number ~ '^[0-9]{6}$'", name: "book_copies_serial_format"
    end
  end
end
