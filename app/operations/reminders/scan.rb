module Reminders
  class Scan
    def self.call
      Loan.where(returned_at: nil, due_on: ReminderPolicy.dates).find_each do |loan|
        reminder = loan.with_lock do
          kind = ReminderPolicy.kind(loan)
          LoanReminder.find_or_create_by!(loan: loan, kind: kind) if kind
        end
        yield reminder if reminder && !reminder.sent_at
      end
    end
  end
end
