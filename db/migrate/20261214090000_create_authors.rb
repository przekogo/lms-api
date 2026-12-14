class CreateAuthors < ActiveRecord::Migration[8.1]
  def change
    create_table :authors do |table|
      table.text :name, null: false
      table.timestamps
      table.check_constraint "name ~ '[^[:space:]]'", name: "authors_name_not_blank"
    end
  end
end
