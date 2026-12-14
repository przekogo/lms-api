class ReminderMailer < ApplicationMailer
  def due(reminder)
    raise "No production mail transport configured" unless Rails.env.local?

    loan = reminder.loan
    copy = loan.book_copy
    subject = reminder.kind == "due_today" ? "Book due today" : "Book due in three days"
    mail(to: loan.reader.email, subject: subject,
         body: "#{copy.book.title} (#{copy.serial_number}) is due on #{loan.due_on.iso8601}.")
  end
end
