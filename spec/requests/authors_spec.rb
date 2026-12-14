require_relative "../rails_helper"

RSpec.describe "Authors", type: :request do
  let(:path) { "/api/v1/authors" }
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def check_response(status)
    expect(response).to have_http_status(status)
    contract.validate_request(request, raise_error: true) if response.successful?
    contract.validate_response(request, response, raise_error: true)
    response.parsed_body
  end

  it "registers namesakes with distinct numeric IDs" do
    ids = Array.new(2) do
      post path, params: { name: "Ada" }, as: :json
      check_response(201).dig("data", "id")
    end
    expect(Author.where(name: "Ada").order(:id).ids).to eq(ids)
  end

  it "rejects blank names" do
    post path, params: { name: " \t" }, as: :json
    expect(check_response(422).dig("errors", 0, "field")).to eq("name")
  end

  [{}, { name: 1 }, { name: "Ada", id: 2 }].each do |body|
    it "rejects malformed input #{body}" do
      post path, params: body, as: :json
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end
  end

  it "matches literal substrings without case sensitivity in ID order", :aggregate_failures do
    %w[Zed%_ ed12 AEd%_].each { |name| Author.create!(name: name) }
    get path, params: { name: "eD%_" }
    result = check_response(200)
    expect(result["data"].pluck("name")).to eq(%w[Zed%_ AEd%_])
    expect(result["meta"]).to eq("page" => 1, "per_page" => 25, "total_count" => 2)
  end

  it "returns a partial last page and an empty next page", :aggregate_failures do
    authors = Array.new(3) { Author.create!(name: "Ada") }
    get path, params: { page: 2, per_page: 2 }
    expect(check_response(200)["data"]).to eq([authors.last.slice(:id, :name)])
    get path, params: { page: 3, per_page: 2 }
    expect(check_response(200)).to eq("data" => [], "meta" => { "page" => 3, "per_page" => 2, "total_count" => 3 })
  end

  it "caps page size" do
    get path, params: { per_page: 101 }
    expect(check_response(200).dig("meta", "per_page")).to eq(100)
  end

  [{ unknown: 1 }, { name: ["Ada"] }].each do |query|
    it "rejects malformed filters #{query}" do
      get path, params: query
      expect(check_response(400).dig("errors", 0, "code")).to eq("bad_request")
    end
  end

  [{ name: " " }, { page: 0 }, { per_page: -1 }, { page: "2x" }].each do |query|
    it "rejects invalid values #{query}" do
      get path, params: query
      expect(check_response(422).dig("errors", 0, "field")).to eq(query.keys.first.to_s)
    end
  end
end
