require_relative "../rails_helper"

RSpec.describe "Loan returns", type: :request do
  let(:author) { Author.create!(name: "Ada") }
  let(:book) { Book.create!(author: author, title: "World") }
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def check_response(status)
    expect(response).to have_http_status(status)
    contract.validate_request(request, raise_error: true) if response.successful?
    contract.validate_response(request, response, raise_error: true)
    response.parsed_body
  end

  describe "PUT /loans/:id/return" do
    include ActiveSupport::Testing::TimeHelpers

    let(:copy) { Catalog::AddCopy.call(book: book, serial_number: "000012") }
    let(:loan) { borrow_copy }

    def return_path
      "/api/v1/loans/#{loan.id}/return"
    end

    def borrow_copy
      Circulation::BorrowCopy.call(copy: copy, reader: FactoryBot.create(:reader))
    end

    def return_copy
      put return_path
      check_response(200)
    end

    it "records server time and restores availability", :aggregate_failures do
      timestamp = loan.borrowed_at.utc.change(usec: 0) + 1.hour
      travel_to(timestamp) { put return_path }
      expect(check_response(200).fetch("data")).to eq("id" => loan.id, "returned_at" => timestamp.iso8601(3))
      expect(loan.reload.returned_at).to eq(timestamp)
      expect(book.reload.available_copies_count).to eq(1)
    end

    it "preserves the next reader's loan on replay", :aggregate_failures do
      original = return_copy
      newer = borrow_copy
      travel(1.hour) { expect(return_copy).to eq(original) }
      expect(newer.reload.returned_at).to be_nil
      expect(book.reload.available_copies_count).to eq(0)
    end

    it "rejects even an empty JSON object", :aggregate_failures do
      put return_path, params: {}, as: :json
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
      expect(loan.reload.returned_at).to be_nil
    end

    it "rejects query parameters" do
      put "#{return_path}?returned_at=now"
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end

    it "reports a missing loan" do
      put "/api/v1/loans/#{loan.id + 1}/return"
      expect(check_response(404).dig("errors", 0, "code")).to eq("not_found")
    end
  end
end
