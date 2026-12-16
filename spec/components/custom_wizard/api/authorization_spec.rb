# frozen_string_literal: true

describe CustomWizard::Api::Authorization do
  let(:token_url) { "https://myexternalapi.com/oauth/token" }
  let(:token_query) do
    { grant_type: "client_credentials", client_id: "client", client_secret: "secret" }
  end

  before do
    CustomWizard::Api.set("my_api", title: "My API")
    described_class.set(
      "my_api",
      auth_type: "oauth_2",
      token_url: token_url,
      client_id: "client",
      client_secret: "secret",
    )
  end

  describe ".get_token" do
    it "requests a token and stores it" do
      stub_request(:get, token_url).with(query: token_query).to_return(
        status: 200,
        body: { access_token: "abc123", token_type: "bearer" }.to_json,
      )

      described_class.get_token("my_api")

      expect(described_class.get("my_api").access_token).to eq("abc123")
      expect(CustomWizard::Api::LogEntry.list("my_api").first.status).to eq("SUCCESS")
    end

    it "returns an error and logs a failure when the request can't be made" do
      stub_request(:get, token_url).with(query: token_query).to_raise(Errno::ECONNREFUSED)

      result = described_class.get_token("my_api")

      expect(result["error"]).to be_present
      expect(described_class.get("my_api").access_token).to be_nil
      expect(CustomWizard::Api::LogEntry.list("my_api").first.status).to eq("FAILURE")
    end
  end
end
