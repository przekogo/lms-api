require_relative "../rails_helper"

RSpec.describe "Catalog retirement", type: :request do
  let(:book) { Book.create!(author: Author.create!(name: "Ada"), title: "New World") }
  let(:copy) { Catalog::AddCopy.call(book: book, serial_number: "000012") }
  let(:reader) { FactoryBot.create(:reader) }
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def book_path
    "/api/v1/books/#{book.id}"
  end

  def copy_path
    "/api/v1/book_copies/#{copy.serial_number}"
  end

  def check_response(status)
    expect(response).to have_http_status(status)
    contract.validate_request(request, raise_error: true)
    contract.validate_response(request, response, raise_error: true)
    response.parsed_body
  end

  def retire(path)
    delete path
    check_response(204)
  end

  it "counts retirement once and keeps empty titles visible", :aggregate_failures do
    2.times { retire(copy_path) }
    get "/api/v1/books"
    expect(check_response(200)["data"]).to contain_exactly(include("id" => book.id, "available_copies_count" => 0))
    get "/api/v1/book_copies"
    expect(check_response(200)["data"]).to be_empty
  end

  it "preserves history after title retirement" do
    loan = Circulation::BorrowCopy.call(copy: copy, reader: reader)
    put "/api/v1/loans/#{loan.id}/return"
    2.times { retire(book_path) }
    get copy_path
    expect(check_response(200)["data"]).to include("status" => "retired", "loans" => [include("id" => loan.id)])
  end

  it "hides retired books but retains details", :aggregate_failures do
    retire(book_path)
    get book_path
    expect(check_response(200)["data"]["author"]).to eq(book.author.slice(:id, :name))
    get "/api/v1/books"
    expect(check_response(200)["data"]).to be_empty
  end

  def reject_retirements
    [copy_path, book_path].each do |path|
      delete path
      check_response(409)
    end
  end

  it "rejects both retirements without touching the first copy", :aggregate_failures do
    first = Catalog::AddCopy.call(book: book, serial_number: "000011")
    Circulation::BorrowCopy.call(copy: copy, reader: reader)
    reject_retirements
    expect([first.reload, copy.reload, book.reload].map(&:retired_at)).to all(be_nil)
    expect(book.available_copies_count).to eq(1)
  end

  it "reserves the normalized identity even for retired empty books" do
    retire(book_path)
    post "/api/v1/books", params: { author_id: book.author_id, title: " NEW\t world " }, as: :json
    expect(check_response(409).dig("errors", 0, "code")).to eq("book_retired")
  end

  it "rejects additions to retired books" do
    retire(book_path)
    post "#{book_path}/copies", params: { serial_number: "000001" }, as: :json
    expect(check_response(409).dig("errors", 0, "code")).to eq("book_retired")
  end

  it "rejects lending after individual retirement" do
    retire(copy_path)
    post "#{copy_path}/loans", params: { card_number: reader.card_number }, as: :json
    check_response(409)
    expect(Loan.where(book_copy: copy)).not_to exist
  end

  it "rejects serial reuse after individual retirement" do
    retire(copy_path)
    post "#{book_path}/copies", params: { serial_number: copy.serial_number }, as: :json
    check_response(409)
    expect(book.reload.available_copies_count).to eq(0)
  end
end
