# frozen_string_literal: true

require "spec_helper"

RSpec.describe Asaas::Resources::MyAccount do
  describe ".status" do
    it "GETs /myAccount/status and returns an AsaasObject" do
      body = {
        "id" => "a910f50b-8745-4bc6-89fe-f1931c6a2e05",
        "commercialInfo" => "APPROVED",
        "bankAccountInfo" => "PENDING",
        "documentation" => "AWAITING_APPROVAL",
        "general" => "PENDING"
      }
      stub_asaas(:get, "/myAccount/status", body: body)

      result = described_class.status

      expect(result).to be_a(Asaas::AsaasObject)
      expect(result.commercialInfo).to eq("APPROVED")
      expect(result.general).to eq("PENDING")
    end

    it "uses a per-call api_key" do
      stub = stub_request(:get, "#{ASAAS_BASE_URL}/myAccount/status")
             .with(headers: { "access_token" => "aact_sub_key" })
             .to_return(status: 200, body: { "general" => "APPROVED" }.to_json)

      described_class.status(api_key: "aact_sub_key")

      expect(stub).to have_been_requested
    end

    it "forwards retryable and timeout to the SDK client" do
      client = instance_double(Asaas::Client)
      allow(described_class).to receive(:client).with({ timeout: 3, retryable: false }).and_return(client)
      expect(client).to receive(:request).with(:get, "/myAccount/status", params: {}, idempotency_key: nil,
                                                                          retryable: false, timeout: 3)
                                         .and_return({ "general" => "PENDING" })

      result = described_class.status(timeout: 3, retryable: false)

      expect(result.general).to eq("PENDING")
    end
  end

  describe ".commercial_info" do
    it "GETs the authenticated account's commercial info and returns an AsaasObject" do
      response_body = { "incomeValue" => 24_000.0, "site" => "https://scoby.example" }
      request = stub_request(:get, "#{ASAAS_BASE_URL}/myAccount/commercialInfo/")
                .with(body: "", headers: { "access_token" => "aact_sub_key" })
                .to_return(status: 200, body: response_body.to_json)

      result = described_class.commercial_info(api_key: "aact_sub_key")

      expect(request).to have_been_requested.once
      expect(result).to be_a(Asaas::AsaasObject)
      expect(result.incomeValue).to eq(24_000.0)
      expect(result.site).to eq("https://scoby.example")
    end

    it "forwards retryable and timeout to the SDK client" do
      client = instance_double(Asaas::Client)
      allow(described_class).to receive(:client).with({ timeout: 3, retryable: false }).and_return(client)
      expect(client).to receive(:request).with(:get, "/myAccount/commercialInfo/", params: {}, idempotency_key: nil,
                                                                                   retryable: false, timeout: 3)
                                         .and_return({ "companyName" => "Scoby" })

      result = described_class.commercial_info(timeout: 3, retryable: false)

      expect(result.companyName).to eq("Scoby")
    end
  end

  describe ".wallets" do
    it "forwards retryable and timeout to the SDK client" do
      client = instance_double(Asaas::Client)
      allow(described_class).to receive(:client).with({ timeout: 3, retryable: false }).and_return(client)
      expect(client).to receive(:request).with(:get, "/wallets/", params: {}, retryable: false, timeout: 3)
                                         .and_return(list_response([]))

      result = described_class.wallets(timeout: 3, retryable: false)

      expect(result).to be_a(Asaas::ListObject)
      expect(result.to_a).to eq([])
    end
  end

  describe ".update_commercial_info" do
    it "does not retry when retryable is false" do
      Asaas.configure do |config|
        config.max_retries = 2
        config.retry_delay = 0
      end
      request = stub_request(:post, "#{ASAAS_BASE_URL}/myAccount/commercialInfo/")
                .to_return(status: 503, body: {}.to_json)

      expect do
        described_class.update_commercial_info(
          { incomeValue: 24_000.0 },
          api_key: "aact_sub_key",
          retryable: false
        )
      end.to raise_error(Asaas::ServerError)

      expect(request).to have_been_requested.once
    end

    it "keeps retrying by default" do
      Asaas.configure do |config|
        config.max_retries = 1
        config.retry_delay = 0
      end
      request = stub_request(:post, "#{ASAAS_BASE_URL}/myAccount/commercialInfo/")
                .to_return(
                  { status: 503, body: {}.to_json },
                  { status: 200, body: { "incomeValue" => 24_000.0 }.to_json }
                )

      result = described_class.update_commercial_info(
        { incomeValue: 24_000.0 },
        api_key: "aact_sub_key"
      )

      expect(request).to have_been_requested.twice
      expect(result.incomeValue).to eq(24_000.0)
    end

    it "POSTs the full commercial profile and returns an AsaasObject" do
      profile = {
        incomeValue: 24_000.0,
        companyName: "Scoby",
        site: "https://scoby.example"
      }
      response_body = { "incomeValue" => 24_000.0, "status" => "PENDING" }
      request = stub_request(:post, "#{ASAAS_BASE_URL}/myAccount/commercialInfo/")
                .with(body: profile.to_json, headers: { "access_token" => "aact_sub_key" })
                .to_return(status: 200, body: response_body.to_json)

      result = described_class.update_commercial_info(profile, api_key: "aact_sub_key")

      expect(request).to have_been_requested.once
      expect(result).to be_a(Asaas::AsaasObject)
      expect(result.incomeValue).to eq(24_000.0)
      expect(result.status).to eq("PENDING")
    end
  end
end
