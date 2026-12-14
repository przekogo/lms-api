require_relative "../../rails_helper"

RSpec.describe Reminders::Scan do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "World") }
  let(:reader) { FactoryBot.create(:reader) }
  let(:loan) { create_loan(0) }

  before { ActionMailer::Base.deliveries.clear }

  def create_loan(days, serial = "000001")
    copy = Catalog::AddCopy.call(book: book, serial_number: serial)
    Loan.create!(book_copy: copy, reader: reader, borrowed_at: 30.days.ago, due_on: Date.current + days)
  end

  def dispatch
    described_class.call { |reminder| Reminders::Deliver.call(reminder) }
  end

  def scanned_reminder
    loan
    described_class.call { |reminder| return reminder }
  end

  it "sends each kind once on its local date" do
    create_loan(3)
    2.times { dispatch }
    travel 3.days
    2.times { dispatch }
    expect(ActionMailer::Base.deliveries.map(&:subject)).to eq(["Book due in three days", "Book due today"])
  end

  it "addresses the reader with current copy and due details", :aggregate_failures do
    loan
    dispatch
    message = ActionMailer::Base.deliveries.fetch(0)
    expect(message.to).to eq([reader.email])
    expect(message.body.decoded).to include("World", "000001", loan.due_on.iso8601)
  end

  it "skips returned, overdue and unrelated loans" do
    loan.update!(returned_at: Time.current)
    create_loan(-1, "000002")
    create_loan(2, "000003")
    expect { dispatch }.not_to change(LoanReminder, :count)
  end

  it "leaves failed mail pending", :aggregate_failures do
    pending = scanned_reminder
    allow(ReminderMailer).to receive(:due).and_raise(IOError)
    expect { dispatch }.to raise_error(IOError)
    expect(pending.reload.sent_at).to be_nil
  end

  it "delivers pending mail on rescan" do
    pending = scanned_reminder
    expect { dispatch }.to change { pending.reload.sent_at }.from(nil)
  end

  it "rechecks returns after scanning" do
    reminder = scanned_reminder
    Circulation::ReturnCopy.call(loan: loan)
    Reminders::Deliver.call(reminder)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "skips stale work after local midnight" do
    reminder = scanned_reminder
    travel_to Date.tomorrow.beginning_of_day
    Reminders::Deliver.call(reminder)
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  it "rejects duplicate records in PostgreSQL" do
    reminder = LoanReminder.create!(loan: loan, kind: "due_today")
    expect { reminder.dup.save! }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "queues one delivery for each pending reminder" do
    loan
    create_loan(3, "000002")
    expect { ScanLoanRemindersJob.perform_now }.to have_enqueued_job(DeliverLoanReminderJob).twice
  end

  def scan_batch
    pending = []
    described_class.call { |reminder| pending << reminder }
    pending
  end

  def batch_queries
    queries = []
    capture = ->(event) { queries << event.payload[:sql] }
    ActiveSupport::Notifications.subscribed(capture, "sql.active_record") { scan_batch }
    queries.grep(/^(SELECT|INSERT).*"(loans|loan_reminders)"/)
  end

  it "drops a batch when the scan dates became stale before locking" do
    loan
    allow(ReminderPolicy).to receive(:dates).and_return([loan.due_on])
    travel 1.day
    expect { scan_batch }.not_to change(LoanReminder, :count)
  end

  it "bounds SQL for a mixed batch", :aggregate_failures do
    20.times { |i| create_loan(i.even? ? 0 : 3, (100_000 + i).to_s) }
    expect(batch_queries.size).to be_between(1, 4)
    expect(LoanReminder.count).to eq(20)
  end

  it "recovers only pending reminders in a mixed batch" do
    loan
    create_loan(3, "000002")
    pending = scan_batch
    pending.pop.update!(sent_at: Time.current)
    expect(scan_batch).to match_array(pending)
  end

  def fail_enqueue
    loan
    adapter = DeliverLoanReminderJob.queue_adapter
    allow(adapter).to receive(:enqueue).and_raise(ActiveJob::EnqueueError)
    expect { ScanLoanRemindersJob.perform_now }.to raise_error(ActiveJob::EnqueueError)
    allow(adapter).to receive(:enqueue).and_call_original
  end

  it "recovers a failed enqueue on the next scan", :aggregate_failures do
    fail_enqueue
    pending = LoanReminder.sole
    expect { ScanLoanRemindersJob.perform_now }.to have_enqueued_job(DeliverLoanReminderJob).with(pending.id)
  end

  it "skips a retry after the due date", :aggregate_failures do
    pending = scanned_reminder
    allow(ReminderMailer).to receive(:due).and_raise(IOError)
    expect { DeliverLoanReminderJob.perform_now(pending.id) }.to have_enqueued_job(DeliverLoanReminderJob)
    travel 1.day
    expect { perform_enqueued_jobs }.not_to(change { pending.reload.sent_at })
  end

  it "surfaces transient errors after four attempts", :aggregate_failures do
    pending = scanned_reminder
    allow(ReminderMailer).to receive(:due).and_raise(IOError)
    DeliverLoanReminderJob.perform_now(pending.id)
    expect { 3.times { perform_enqueued_jobs } }.to raise_error(IOError)
    expect(ReminderMailer).to have_received(:due).exactly(4).times
  end

  it "surfaces unexpected delivery failures immediately" do
    pending = scanned_reminder
    allow(ReminderMailer).to receive(:due).and_raise(ArgumentError)
    expect { DeliverLoanReminderJob.perform_now(pending.id) }.to raise_error(ArgumentError)
  end

  def delivery_locks(reminder)
    tables = []
    record = lambda do |event|
      sql = event.payload[:sql]
      tables << sql[/FROM "([^"]+)"/, 1] if sql.include?("FOR UPDATE")
    end
    ActiveSupport::Notifications.subscribed(record, "sql.active_record") { Reminders::Deliver.call(reminder) }
    tables
  end

  it "locks the loan before the reminder during delivery" do
    reminder = scanned_reminder
    expect(delivery_locks(reminder)).to eq(%w[loans loan_reminders])
  end

  it "does not backfill a missed reminder day" do
    create_loan(4)
    dispatch
    travel 2.days
    expect { dispatch }.not_to change(LoanReminder, :count)
  end

  def fail_first_attempt(pending)
    allow(ReminderMailer).to receive(:due).and_raise(IOError)
    DeliverLoanReminderJob.perform_now(pending.id)
    expect(pending.reload.sent_at).to be_nil
    allow(ReminderMailer).to receive(:due).and_call_original
  end

  it "recovers pending mail on a same-day retry", :aggregate_failures do
    pending = scanned_reminder
    fail_first_attempt(pending)
    expect { perform_enqueued_jobs }.to change { pending.reload.sent_at }.from(nil)
    expect(ActionMailer::Base.deliveries.size).to eq(1)
  end
end
