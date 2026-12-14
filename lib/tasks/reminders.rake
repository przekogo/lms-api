namespace :reminders do
  desc "Deliver unsent reminders for open loans due today or in three days"
  task dispatch: :environment do
    Reminders::Scan.call { |reminder| Reminders::Deliver.call(reminder) }
  end
end
