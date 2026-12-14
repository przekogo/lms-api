require_relative "../rails_helper"

RSpec.describe "API contract", type: :request do
  let(:schemas) { YAML.load_file(Rails.root.join("docs/openapi.yaml")).dig("components", "schemas") }
  let(:error_schema) { JSONSchemer.schema(schemas.fetch("Errors")) }

  def expect_error(status, code)
    expect(response).to have_http_status(status)
    expect(response.parsed_body.dig("errors", 0, "code")).to eq(code)
    expect(error_schema.valid?(response.parsed_body)).to be(true)
  end

  it "returns JSON for missing routes" do
    get "/api/v1/missing"
    expect_error(404, "not_found")
  end

  it "rejects unknown fields" do
    post "/api/v1/missing", params: { unexpected: true }, as: :json
    expect_error(400, "bad_request")
  end

  it "rejects malformed JSON" do
    post "/api/v1/missing", params: "{", headers: { "CONTENT_TYPE" => "application/json" }
    expect_error(400, "bad_request")
  end

  it "checks resource envelopes" do
    resource = JSONSchemer.schema(schemas.fetch("Resource"))
    expect(resource.valid?({ "data" => {} })).to be(true)
  end

  it "checks pagination envelopes", :aggregate_failures do
    collection = JSONSchemer.schema(schemas.fetch("Collection"))
    meta = { "page" => 1, "per_page" => 25, "total_count" => 0 }
    expect(collection.valid?({ "data" => [], "meta" => meta })).to be(true)
    expect(collection.valid?({ "data" => [] })).to be(false)
    expect(collection.valid?({ "data" => [], "meta" => meta.merge("per_page" => 101) })).to be(false)
  end

  context "when persistence fails" do
    before do
      controller = Api::V1::BaseController.new
      allow(controller).to receive(:not_found).and_raise(failure)
      allow(Api::V1::BaseController).to receive(:new).and_return(controller)
    end

    context "with a missing record" do
      let(:failure) { ActiveRecord::RecordNotFound.new }

      it "maps to not found" do
        get "/api/v1/missing"
        expect_error(404, "not_found")
      end
    end

    context "with a duplicate record" do
      let(:failure) { ActiveRecord::RecordNotUnique.new }

      it "maps to conflict" do
        get "/api/v1/missing"
        expect_error(409, "conflict")
      end
    end

    context "with invalid attributes" do
      let(:failure) do
        record = stub_const("ContractRecord", Struct.new(:title) { include ActiveModel::Model }).new
        record.errors.add(:title, :invalid)
        ActiveRecord::RecordInvalid.new(record)
      end

      it "identifies the field", :aggregate_failures do
        get "/api/v1/missing"
        expect_error(422, "invalid")
        expect(response.parsed_body.dig("errors", 0, "field")).to eq("title")
      end
    end
  end
end
