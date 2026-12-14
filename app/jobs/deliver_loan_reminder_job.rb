class DeliverLoanReminderJob < ApplicationJob
  retry_on IOError, Timeout::Error, ActiveRecord::Deadlocked, wait: :polynomially_longer, attempts: 4

  def perform(reminder_id)
    Reminders::Deliver.call(LoanReminder.find(reminder_id))
  end
end
