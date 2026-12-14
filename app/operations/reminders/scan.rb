module Reminders
  class Scan
    def self.call(&block)
      Loan.where(returned_at: nil, due_on: ReminderPolicy.dates).in_batches do |batch|
        pending(batch).each(&block)
      end
    end

    def self.pending(batch)
      Loan.transaction do
        rows = batch.order(:id).lock.filter_map do |loan|
          kind = ReminderPolicy.kind(loan)
          { loan_id: loan.id, kind: kind } if kind
        end
        next [] if rows.empty?

        # Policy supplies valid kinds. The unique index preserves earlier sends on rescan.
        LoanReminder.insert_all(rows) # rubocop:disable Rails/SkipsModelValidations
        keys = rows.map { |row| row.values_at(:loan_id, :kind) }
        LoanReminder.where(%i[loan_id kind] => keys, sent_at: nil).to_a
      end
    end
    private_class_method :pending
  end
end
