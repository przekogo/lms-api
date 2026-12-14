class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |table|
      table.references :author, null: false, foreign_key: true, index: false
      table.text :title, null: false
      table.integer :available_copies_count, null: false, default: 0
      table.timestamps
      table.check_constraint "title ~ '[^[:space:]]'", name: "books_title_not_blank"
      table.check_constraint "available_copies_count >= 0", name: "books_nonnegative_availability"
    end

    add_index :books, "author_id, lower(btrim(regexp_replace(title, '[[:space:]]+', ' ', 'g')))",
              unique: true, name: "books_author_normalized_title"
  end
end
