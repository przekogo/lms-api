require_relative "../rails_helper"

RSpec.describe Circulation, :aggregate_failures do
  self.use_transactional_tests = false

  let(:author) { Author.create!(name: "Concurrent author") }
  let(:book) { Book.create!(author: author, title: "Concurrent title") }
  let(:copy) { Catalog::AddCopy.call(book: book, serial_number: "000001") }
  let(:reader) { FactoryBot.create(:reader) }

  after do
    books = Book.where(author: author)
    copies = BookCopy.where(book: books)
    loans = Loan.where(book_copy: copies)
    LoanReminder.where(loan: loans).delete_all
    loans.delete_all
    copies.delete_all
    books.delete_all
    author.destroy!
    reader.destroy!
  end

  def race(*actions, conflicts: [])
    barrier = Concurrent::CyclicBarrier.new(actions.size)
    workers = actions.map { |action| worker(barrier, action, conflicts) }
    workers.map do |thread|
      raise "Worker timeout" unless thread.join(10)

      thread.value
    end
  ensure
    workers&.each(&:kill)
    workers&.each { |thread| thread.join(2) }
  end

  def worker(barrier, action, conflicts)
    Thread.new do
      Book.connection_pool.with_connection do
        raise "Barrier timeout" unless barrier.wait(5)

        action.call
      rescue *conflicts => e
        e.class
      end
    end
  end

  def borrow(target = copy)
    item = BookCopy.find(target.id)
    borrower = Reader.find(reader.id)
    -> { Circulation::BorrowCopy.call(copy: item, reader: borrower) }
  end

  def add(serial)
    title = Book.find(book.id)
    -> { Catalog::AddCopy.call(book: title, serial_number: serial) }
  end

  def retire_book
    title = Book.find(book.id)
    -> { Catalog::RetireBook.call(book: title) }
  end

  def expect_stock(title, *statuses)
    copies = BookCopy.where(book: title)
    expect(copies.map(&:status)).to match_array(statuses)
    expect(title.reload.available_copies_count).to eq(statuses.count("available"))
    expect(open_count(copies)).to eq(statuses.count("borrowed"))
  end

  def open_count(copies)
    Loan.where(book_copy: copies, returned_at: nil).count
  end

  def create_title(title, serial)
    writer = Author.find(author.id)
    -> { Catalog::CreateBook.call(author: writer, title: title, serial_number: serial) }
  end

  it "creates one normalized title and only its winning copy" do
    actions = [create_title("The Book", "000001"), create_title("  THE  book ", "000002")]
    results = race(*actions, conflicts: [Catalog::CreateBook::AlreadyExists])
    expect(results).to contain_exactly(a_kind_of(Book), Catalog::CreateBook::AlreadyExists)
    expect_stock(Book.where(author: author).sole, "available")
  end

  it "counts both concurrent additions" do
    race(add("000001"), add("000002"))
    expect_stock(book, "available", "available")
  end

  it "lends a copy only once" do
    results = race(borrow, borrow, conflicts: [Circulation::BorrowCopy::Unavailable])
    expect(results).to contain_exactly(a_kind_of(Loan), Circulation::BorrowCopy::Unavailable)
    expect_stock(book, "borrowed")
  end

  it "counts both loans on different copies" do
    race(borrow, borrow(add("000002").call))
    expect_stock(book, "borrowed", "borrowed")
  end

  def return_loan(loan)
    stale = Loan.find(loan.id)
    -> { Circulation::ReturnCopy.call(loan: stale).returned_at }
  end

  it "returns the same timestamp and credits the return once" do
    loan = borrow.call
    timestamps = race(return_loan(loan), return_loan(loan))
    expect(timestamps).to eq([loan.reload.returned_at] * 2)
    expect_stock(book, "available")
  end

  def expect_exclusive_retirement(retire)
    results = race(borrow, retire, conflicts: [Circulation::BorrowCopy::Unavailable, BookCopy::Borrowed])
    if results.first == Circulation::BorrowCopy::Unavailable
      expect(results.last).to be(true)
      expect_stock(book, "retired")
    else
      expect(results).to match([a_kind_of(Loan), BookCopy::Borrowed])
      expect_stock(book, "borrowed")
    end
  end

  it "excludes borrowing during copy retirement" do
    item = BookCopy.find(copy.id)
    expect_exclusive_retirement(-> { Catalog::RetireCopy.call(copy: item) })
    expect(book.reload.retired_at).to be_nil
  end

  it "excludes borrowing during title retirement" do
    copy
    expect_exclusive_retirement(retire_book)
    expect(book.reload.retired_at).to eq(copy.reload.retired_at)
  end

  it "retires a concurrent addition or rejects it" do
    result = race(add("000001"), retire_book, conflicts: [Book::Retired]).first
    expect(book.reload.retired_at).to be_present
    statuses = result == Book::Retired ? [] : ["retired"]
    expect_stock(book, *statuses)
  end

  it "rolls back a return when the counter write fails" do
    loan = borrow.call
    allow(loan.book_copy.book).to receive(:update!).and_raise(ActiveRecord::RecordNotSaved)
    expect { Circulation::ReturnCopy.call(loan: loan) }.to raise_error(ActiveRecord::RecordNotSaved)
    expect(loan.reload.returned_at).to be_nil
    expect_stock(book, "borrowed")
  end

  it "rolls back retirement when the counter write fails" do
    allow(copy.book).to receive(:update!).and_raise(ActiveRecord::RecordNotSaved)
    expect { Catalog::RetireCopy.call(copy: copy) }.to raise_error(ActiveRecord::RecordNotSaved)
    expect_stock(book, "available")
  end

  it "rolls back an addition when the counter write fails" do
    allow(book).to receive(:update!).and_raise(ActiveRecord::RecordNotSaved)
    expect { Catalog::AddCopy.call(book: book, serial_number: "000001") }.to raise_error(ActiveRecord::RecordNotSaved)
    expect_stock(book)
  end

  def expect_step(*statuses)
    result = yield
    expect_stock(book, *statuses)
    result
  end

  it "preserves the new loan when replaying an earlier return" do
    first = expect_step("borrowed") { borrow.call }
    expect_step("available") { return_loan(first).call }
    second = expect_step("borrowed") { borrow.call }
    expect_step("borrowed") { return_loan(first).call }
    expect_step("available") { return_loan(second).call }
  end

  it "counts each retirement once across a mixed collection" do
    expect_step("available") { copy }
    expect_step("available", "available") { add("000002").call }
    2.times { expect_step("retired", "available") { Catalog::RetireCopy.call(copy: copy) } }
    2.times { expect_step("retired", "retired") { retire_book.call } }
  end

  describe "reminder delivery" do
    before { ActionMailer::Base.deliveries.clear }

    def scan
      loan = borrow.call
      loan.update!(due_on: Date.current)
      Reminders::Scan.call { |reminder| return reminder }
    end

    def deliver(reminder)
      -> { DeliverLoanReminderJob.perform_now(reminder.id) }
    end

    it "sends once when two workers process the same reminder" do
      reminder = scan
      race(deliver(reminder), deliver(reminder))
      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(reminder.reload.sent_at).to be_present
    end

    def wait_for_return
      sql = "SELECT EXISTS (SELECT FROM pg_stat_activity WHERE pg_backend_pid() = ANY(pg_blocking_pids(pid)))"
      Timeout.timeout(5) do
        Loan.connection_pool.with_connection do |connection|
          Thread.pass until connection.select_value(sql)
        end
      end
    end

    def pause_mail(started)
      allow(ReminderMailer).to receive(:due).and_wrap_original do |mailer, reminder|
        started << true
        wait_for_return
        mailer.call(reminder)
      end
    end

    def race_return(reminder)
      started = Queue.new
      pause_mail(started)
      close = return_loan(reminder.loan)
      race(deliver(reminder), -> { started.pop(timeout: 5) && close.call })
    end

    it "holds the loan until delivery commits before allowing a return" do
      reminder = scan
      race_return(reminder)
      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(reminder.loan.reload.returned_at).to be_present
      expect(reminder.reload.sent_at).to be_present
    end
  end
end
