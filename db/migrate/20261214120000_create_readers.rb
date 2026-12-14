class CreateReaders < ActiveRecord::Migration[8.1]
  def change
    create_table :readers do |table|
      table.text :full_name, null: false
      table.text :card_number, null: false, index: { unique: true }
      table.text :email, null: false
      table.timestamps
      table.check_constraint "card_number ~ '^[0-9]{6}$'", name: "readers_card_format"
      table.check_constraint "full_name ~ '[^[:space:]]'", name: "readers_name_present"
      table.check_constraint "email <> '' AND email !~ '^[[:space:]]|[[:space:]]$'", name: "readers_email_trimmed"
    end

    add_index :readers, "lower(email)", unique: true, name: "index_readers_on_lower_email"
  end
end
