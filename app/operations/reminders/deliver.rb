module Reminders
  class Deliver
    def self.call(reminder)
      loan = reminder.loan
      loan.with_lock do
        reminder.lock!
        next if reminder.sent_at || ReminderPolicy.kind(loan) != reminder.kind

        ReminderMailer.due(reminder).deliver_now
        reminder.update!(sent_at: Time.current)
      end
    end
  end
end
