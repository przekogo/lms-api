class CreateLoanReminders < ActiveRecord::Migration[8.1]
  def change
    add_index :loans, :due_on, where: "returned_at IS NULL"
    create_table :loan_reminders do |table|
      table.references :loan, null: false, foreign_key: true, index: false
      table.string :kind, null: false
      table.datetime :sent_at
      table.timestamps
      table.index %i[loan_id kind], unique: true
      table.check_constraint "kind IN ('upcoming_due', 'due_today')", name: "loan_reminder_kind"
    end
  end
end
