# frozen_string_literal: true

describe CustomWizard::Api::Endpoint do
  let(:url) { "https://myexternalapi.com/update" }

  before do
    CustomWizard::Api.set("my_api", title: "My API")
    CustomWizard::Api::Authorization.set(
      "my_api",
      auth_type: "basic",
      username: "wizard",
      password: "secret",
    )
    CustomWizard::Api::Endpoint.set(
      "my_api",
      method: "POST",
      url: url,
      content_type: "application/json",
      success_codes: [200],
    )
  end

  let(:endpoint_id) { CustomWizard::Api::Endpoint.list("my_api").first.id }

  describe ".request" do
    it "sends the endpoint's method, headers and body and returns the parsed response" do
      stub_request(:post, url).with(
        body: { data: "some_data" }.to_json,
        headers: {
          "Authorization" => "Basic #{Base64.strict_encode64("wizard:secret")}",
          "Content-Type" => "application/json",
        },
      ).to_return(status: 200, body: { result: "ok" }.to_json)

      result = described_class.request("my_api", endpoint_id, { data: "some_data" })

      expect(result).to eq("result" => "ok")
      expect(CustomWizard::Api::LogEntry.list("my_api").first.status).to eq("SUCCESS")
    end

    it "returns an error and logs a failure when the request can't be made" do
      stub_request(:post, url).to_raise(Errno::ECONNREFUSED)

      result = described_class.request("my_api", endpoint_id, { data: "some_data" })

      expect(result).to eq(error: "API request failed")
      expect(CustomWizard::Api::LogEntry.list("my_api").first.status).to eq("FAIL")
    end
  end
end
