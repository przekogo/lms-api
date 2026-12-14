require_relative "../../rails_helper"

RSpec.describe Reminders::Scan do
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
    loan.update!(returned_at: Time.current)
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
end
