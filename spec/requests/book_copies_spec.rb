require_relative "../rails_helper"

RSpec.describe "Book copies", type: :request do
  let(:path) { "/api/v1/book_copies" }
  let(:author) { Author.create!(name: "Ada") }
  let(:book) { Book.create!(author: author, title: "World") }
  let(:copies) { "/api/v1/books/#{book.id}/copies" }
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def check_response(status)
    expect(response).to have_http_status(status)
    contract.validate_request(request, raise_error: true) if response.successful?
    contract.validate_response(request, response, raise_error: true)
    response.parsed_body
  end

  def create_book(copy)
    post "/api/v1/books", params: { title: "New", author_id: author.id, copy: copy }, as: :json
  end

  describe "POST /book_copies/:serial_number/loans" do
    include ActiveSupport::Testing::TimeHelpers

    before do
      register_copy
      FactoryBot.create(:reader, card_number: "000023")
    end

    def borrow(body = { card_number: "000023" })
      post "#{path}/000012/loans", params: body, as: :json
    end

    it "returns the stored loan and decrements availability", :aggregate_failures do
      travel_to(Time.utc(2024, 1, 30, 12)) { borrow }
      data = check_response(201).fetch("data")
      expect(data).to eq("id" => Loan.sole.id, "serial_number" => "000012", "card_number" => "000023",
                         "borrowed_at" => "2024-01-30T12:00:00.000Z", "due_on" => "2024-02-29", "returned_at" => nil)
      expect(book.reload.available_copies_count).to eq(0)
    end

    it "keeps overdue loans open and rejects another borrowing", :aggregate_failures do
      travel_to(31.days.ago) { borrow }
      expect { borrow }.not_to change(Loan, :count)
      check_response(409)
      expect(book.reload.available_copies_count).to eq(0)
    end

    it "filters copies without exposing readers", :aggregate_failures do
      borrow
      get path, params: { status: "borrowed", book_id: book.id }
      expect(check_response(200).fetch("data").sole.fetch("status")).to eq("borrowed")
      get path, params: { status: "available" }
      expect(check_response(200).fetch("data")).to be_empty
    end

    it "rejects missing readers", :aggregate_failures do
      borrow(card_number: "000024")
      check_response(404)
      expect(book.reload.available_copies_count).to eq(1)
    end

    it "rejects unknown copies" do
      post "#{path}/000013/loans", params: { card_number: "000023" }, as: :json
      expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
    end

    it "rejects invalid cards" do
      borrow(card_number: "23")
      expect(check_response(422).dig("errors", 0, "field")).to eq("card_number")
    end

    it "rejects malformed input" do
      [{}, { card_number: 23 }, { card_number: "000023", extra: true }].each do |body|
        borrow(body)
        expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
      end
    end
  end

  it "creates the first copy atomically", :aggregate_failures do
    create_book(serial_number: "000001")
    data = check_response(201).fetch("data")
    expect(data["available_copies_count"]).to eq(1)
    expect(BookCopy.find_by!(serial_number: "000001").book_id).to eq(data["id"])
  end

  def register_copy
    post copies, params: { serial_number: "000012" }, as: :json
    check_response(201).fetch("data")
  end

  it "returns catalog details" do
    data = register_copy
    expect(data).to include("serial_number" => "000012", "title" => book.title, "status" => "available",
                            "author" => author.slice(:id, :name), "book_id" => book.id)
  end

  it "returns the same copy by serial", :aggregate_failures do
    data = register_copy
    get "#{path}/000012"
    expect(check_response(200).fetch("data")).to eq(data.merge("loans" => []))
    expect(book.reload.available_copies_count).to eq(1)
  end

  describe "GET /book_copies/:serial_number" do
    def copy
      @copy ||= Catalog::AddCopy.call(book: book, serial_number: "000012")
    end

    def history_entry(loan)
      { "id" => loan.id, "borrowed_at" => loan.borrowed_at.utc.iso8601(3), "due_on" => loan.due_on.iso8601,
        "returned_at" => loan.returned_at&.utc&.iso8601(3),
        "reader" => loan.reader.slice(:card_number, :full_name, :email) }
    end

    def loan_at(time, returned: true)
      Loan.create!(book_copy: copy, reader: FactoryBot.create(:reader), borrowed_at: time,
                   due_on: time.to_date + 30, returned_at: returned ? time + 1.hour : nil)
    end

    it "includes open and returned loans with current reader data newest first" do
      current = loan_at(1.day.ago, returned: false)
      past = loan_at(2.days.ago)
      past.reader.update!(full_name: "New Name", email: "new@example.org", card_number: "000042")
      get "#{path}/000012"
      expect(check_response(200).dig("data", "loans")).to eq([history_entry(current), history_entry(past)])
    end

    it "keeps loans and readers off lists" do
      loan_at(1.day.ago, returned: false)
      get path
      expect(check_response(200)["data"].sole.keys).to match_array(%w[serial_number book_id title author status])
    end

    def copy_queries(url)
      queries = []
      capture = ->(event) { queries << event.payload[:sql] }
      ActiveSupport::Notifications.subscribed(capture, "sql.active_record") { get url }
      queries.grep(/SELECT .* FROM "(book_copies|books|authors|loans|readers)"/)
    end

    it "loads a full copy page in bounded queries", :aggregate_failures do
      25.times { |i| Catalog::AddCopy.call(book: book, serial_number: (100_000 + i).to_s) }
      expect(copy_queries(path).size).to be_between(1, 5)
      expect(check_response(200).fetch("data").size).to eq(25)
    end

    it "loads a long history in bounded queries", :aggregate_failures do
      30.times { |offset| loan_at((offset + 1).days.ago) }
      expect(copy_queries("#{path}/000012").size).to be_between(1, 6)
      expect(check_response(200).dig("data", "loans").size).to eq(30)
    end

    it "rejects pagination" do
      register_copy
      get "#{path}/000012", params: { page: 1 }
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end
  end

  it "rejects duplicate serials across books without changing counts", :aggregate_failures do
    Catalog::AddCopy.call(book: book, serial_number: "000123")
    expect { create_book(serial_number: "000123") }.not_to change(Book, :count)
    expect(check_response(409).dig("errors", 0, "code")).to eq("conflict")
  end

  it "does not increment twice" do
    register_copy
    post copies, params: { serial_number: "000012" }, as: :json
    check_response(409)
    expect(book.reload.available_copies_count).to eq(1)
  end

  %W[12345 1234567 abcdef 123456\n].each do |serial|
    it "rolls back invalid serial #{serial.inspect}", :aggregate_failures do
      expect { create_book(serial_number: serial) }.not_to change(Book, :count)
      expect(check_response(422).dig("errors", 0, "field")).to eq("serial_number")
    end
  end

  [nil, {}, { serial_number: 123_456 }, { serial_number: "123456", extra: true }].each do |copy|
    it "rejects malformed copy #{copy.inspect}" do
      create_book(copy)
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end
  end

  it "filters before pagination", :aggregate_failures do
    create_book(serial_number: "000000")
    %w[000002 000001].each { |serial| Catalog::AddCopy.call(book: book, serial_number: serial) }
    get path, params: { book_id: book.id, status: "available", page: 2, per_page: 1 }
    expect(check_response(200)["data"].pluck("serial_number")).to eq(["000001"])
    expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 1, "total_count" => 2)
  end

  it "excludes available copies from borrowed results" do
    register_copy
    get path, params: { status: "borrowed" }
    expect(check_response(200)["data"]).to be_empty
  end

  [{ status: "lost" }, { book_id: 0 }].each do |filters|
    it "rejects #{filters}" do
      get path, params: filters
      expect(check_response(422).dig("errors", 0, "field")).to eq(filters.keys.first.to_s)
    end
  end

  it "rejects unknown filters" do
    get path, params: { unknown: true }
    expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
  end

  it "rejects absent resources", :aggregate_failures do
    get "#{path}/123456"
    expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
    post "/api/v1/books/999999/copies", params: { serial_number: "123456" }, as: :json
    expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
  end
end
