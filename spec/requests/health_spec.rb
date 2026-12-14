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

  it "stays live when the database is unavailable" do
    allow(ActiveRecord::Base).to receive(:with_connection).and_raise(ActiveRecord::ConnectionNotEstablished)
    expect_probe("/up", :ok)
    expect_probe("/ready", :service_unavailable)
  end
end
