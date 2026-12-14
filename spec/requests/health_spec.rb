require_relative "../rails_helper"

RSpec.describe "Health probes", type: :request do
  let(:contract) { OpenapiFirst.load(Rails.root.join("docs/openapi.yaml")) }

  def expect_probe(path, status)
    get path
    expect(response).to have_http_status(status)
    expect(response.body).to be_empty
    contract.validate_request(request, raise_error: true)
    contract.validate_response(request, response, raise_error: true)
  end

  it "reports readiness against PostgreSQL" do
    expect(ActiveRecord::Base.connection_db_config.adapter).to eq("postgresql")
    expect_probe("/ready", :ok)
  end

  it "rejects unknown filters" do
    get "/up", params: { unknown: true }
    expect(response).to have_http_status(:bad_request)
    contract.validate_response(request, response, raise_error: true)
  end

  it "detects response schema drift" do
    get "/up", params: { unknown: true }
    response.body = '{"errors":[{"message":"Missing code"}]}'
    expect { contract.validate_response(request, response, raise_error: true) }
      .to raise_error(OpenapiFirst::ResponseInvalidError)
  end

  it "sanitizes unexpected failures", :aggregate_failures do
    allow(ActiveRecord::Base).to receive(:with_connection).and_raise("private details")
    get "/ready"
    expect(response).to have_http_status(:internal_server_error)
    expect(response.body).not_to include("private details")
    contract.validate_response(request, response, raise_error: true)
  end

  it "stays live when the database is unavailable" do
    allow(ActiveRecord::Base).to receive(:with_connection).and_raise(ActiveRecord::ConnectionNotEstablished)
    expect_probe("/up", :ok)
    expect_probe("/ready", :service_unavailable)
  end
end
