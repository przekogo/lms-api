class LoanReminder < ApplicationRecord
  belongs_to :loan
  validates :kind, inclusion: { in: ReminderPolicy::OFFSETS.keys }
end
