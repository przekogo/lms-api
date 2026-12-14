class ScanLoanRemindersJob < ApplicationJob
  def perform
    Reminders::Scan.call do |reminder|
      job = DeliverLoanReminderJob.new(reminder.id)
      job.enqueue || raise(job.enqueue_error || ActiveJob::EnqueueError.new("Reminder enqueue aborted"))
    end
  end
end
