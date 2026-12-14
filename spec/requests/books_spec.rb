require_relative "../rails_helper"

RSpec.describe "Books", type: :request do
  let(:path) { "/api/v1/books" }
  let(:author) { Author.create!(name: "Ada") }
  let(:title) { "  New\t World  " }
  let(:queries) { [] }
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def check_response(status)
    expect(response).to have_http_status(status)
    contract.validate_request(request, raise_error: true) if response.successful?
    contract.validate_response(request, response, raise_error: true)
    response.parsed_body
  end

  it "preserves the display title and starts at zero", :aggregate_failures do
    post path, params: { title: title, author_id: author.id }, as: :json
    data = check_response(201).fetch("data")
    expect(data).to include("title" => title, "author" => author.slice(:id, :name), "available_copies_count" => 0)
    get "#{path}/#{data.fetch('id')}"
    expect(check_response(200)["data"]).to eq(data)
  end

  it "rejects normalized duplicates within one author" do
    Book.create!(author: author, title: " New\t\n World ")
    post path, params: { title: "new world", author_id: author.id }, as: :json
    expect(check_response(409).dig("errors", 0, "code")).to eq("book_already_exists")
  end

  it "enforces nonnegative counts in PostgreSQL" do
    book = Book.new(author: author, title: "World", available_copies_count: -1)
    expect { book.save! }.to raise_error(ActiveRecord::StatementInvalid, /books_nonnegative_availability/)
  end

  it "combines literal title and author filters before pagination", :aggregate_failures do
    Book.create!(author: Author.create!(name: "Bob"), title: "A%_")
    %w[A%_ A12 BA%_].each { |title| Book.create!(author: author, title: title) }
    get path, params: { author_id: author.id, title: "a%_", page: 2, per_page: 1 }
    expect(check_response(200)["data"].pluck("title")).to eq(["BA%_"])
    expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 1, "total_count" => 2)
  end

  it "loads all authors in one query", :aggregate_failures do
    %w[Ada Bob Eve].each { |name| Book.create!(author: Author.create!(name: name), title: "World") }
    capture = ->(event) { queries << event.payload[:sql] }
    ActiveSupport::Notifications.subscribed(capture, "sql.active_record") { get path }
    expect(check_response(200)["data"].size).to eq(3)
    expect(queries.grep(/FROM "authors"/).size).to eq(1)
  end

  it "rejects missing books" do
    get "#{path}/999999"
    expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
  end

  [{}, { author_id: "1" }, { title: [] }, { available_copies_count: 1 }].each do |fields|
    it "rejects malformed input #{fields}" do
      body = fields.empty? ? {} : { title: "World", author_id: author.id }.merge(fields)
      post path, params: body, as: :json
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end
  end

  it "rejects unknown authors" do
    post path, params: { title: "World", author_id: 999_999 }, as: :json
    expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
  end

  [{ title: " " }, { author_id: 0 }].each do |fields|
    it "rejects invalid input #{fields}" do
      post path, params: { title: "World", author_id: author.id }.merge(fields), as: :json
      expect(check_response(422).dig("errors", 0, "field")).to eq(fields.keys.first.to_s)
    end

    it "rejects invalid filters #{fields}" do
      get path, params: fields
      expect(check_response(422).dig("errors", 0, "field")).to eq(fields.keys.first.to_s)
    end
  end

  it "rejects unknown filters" do
    get path, params: { unknown: 1 }
    expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
  end
end
