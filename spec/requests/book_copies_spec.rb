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
    expect(check_response(200).fetch("data")).to eq(data)
    expect(book.reload.available_copies_count).to eq(1)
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
