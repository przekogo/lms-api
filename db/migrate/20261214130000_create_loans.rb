class CreateLoans < ActiveRecord::Migration[8.1]
  def change
    create_table :loans do |table|
      table.references :book_copy, null: false, foreign_key: true
      table.references :reader, null: false, foreign_key: true
      table.datetime :borrowed_at, null: false
      table.date :due_on, null: false
      table.datetime :returned_at
      table.timestamps
      table.index :book_copy_id, unique: true, where: "returned_at IS NULL", name: "one_open_loan_per_copy"
      table.check_constraint "returned_at >= borrowed_at", name: "loans_return_order"
    end
  end
end
