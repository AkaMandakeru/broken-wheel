# frozen_string_literal: true

require "swagger_helper"

RSpec.describe "API v1 auth social sign-in", type: :request do
  signing_key = OpenSSL::PKey::RSA.new(2048)
  jwk = JWT::JWK.new(signing_key, use: "sig", alg: "RS256")

  around do |example|
    saved = ENV.values_at("GOOGLE_CLIENT_IDS", "APPLE_CLIENT_IDS")
    ENV["GOOGLE_CLIENT_IDS"] = "web-client, ios-client"
    ENV["APPLE_CLIENT_IDS"] = "app.brokenwheels.mobile"
    example.run
  ensure
    ENV["GOOGLE_CLIENT_IDS"], ENV["APPLE_CLIENT_IDS"] = saved
  end

  let(:key_response) { instance_double(Net::HTTPOK, code: "200", body: { keys: [ jwk.export ] }.to_json) }

  before do
    http = instance_double(Net::HTTP, request: key_response)
    allow(Net::HTTP).to receive(:start).and_call_original
    %w[www.googleapis.com appleid.apple.com].each do |host|
      allow(Net::HTTP).to receive(:start).with(host, 443, hash_including(use_ssl: true)).and_yield(http)
    end
  end

  define_method(:google_token) do |key: signing_key, **claims|
    JWT.encode({ iss: "https://accounts.google.com", aud: "web-client", sub: "g-1", exp: 1.hour.from_now.to_i,
                 email: "Ana@example.com", email_verified: true, given_name: "Ana", family_name: "Lima" }.merge(claims),
               key, "RS256", kid: jwk.kid)
  end

  def apple_token(**claims)
    google_token(iss: "https://appleid.apple.com", aud: "app.brokenwheels.mobile", sub: "a-1", email_verified: "true",
                 nonce: OpenSSL::Digest::SHA256.hexdigest("raw-nonce"), given_name: nil, family_name: nil, **claims)
  end

  def sign_in_with(provider, token, **extra)
    post "/api/v1/auth/social", params: { provider: provider, id_token: token, **extra }, as: :json
  end

  path "/api/v1/auth/social" do
    post "Sign in with Google or Apple" do
      tags "Auth"
      description <<~TEXT
        Creates the account on the first sign-in. If the email already has an account, answers 409
        `account_link_required`: send the same request again with that account's `password` to connect them.
        Offer only the providers listed in `/config` `social_providers`.
      TEXT
      security []
      consumes "application/json"
      produces "application/json"
      parameter name: :body, in: :body, schema: {
        type: :object,
        required: %w[provider id_token],
        properties: {
          provider: { type: :string, enum: SocialLogin::PROVIDERS.keys },
          id_token: { type: :string },
          nonce: { type: :string, description: "Required for Apple, which must be given its SHA-256 (hex)" },
          first_name: { type: :string, description: "Apple shares the name only with the app, once" },
          last_name: { type: :string },
          password: { type: :string, description: "Connects an existing account with the same email" },
          device_name: { type: :string }, platform: { type: :string, example: "android" }
        }
      }

      response "201", "signed in" do
        schema type: :object, required: [ "data" ], properties: { data: { "$ref" => "#/components/schemas/session" } }
        let(:body) { { provider: "google", id_token: google_token, platform: "android" } }

        run_test! do
          user = User.find_by!(email: "ana@example.com")
          expect(json_data["user"]["id"]).to eq(user.id)
          expect(user).to have_attributes(first_name: "Ana", last_name: "Lima")
          expect(user.user_identities.pluck(:provider, :uid)).to eq([ [ "google", "g-1" ] ])
          expect(ApiSession.last.platform).to eq("android")
          expect(AnalyticsEvent.where(user: user, event_name: "user_signed_up")).to exist
        end
      end

      response "401", "invalid token, or wrong password when connecting" do
        schema "$ref" => "#/components/schemas/error"
        let(:body) { { provider: "google", id_token: "nope" } }

        run_test! { expect(json_error_code).to eq("invalid_social_token") }
      end

      response "409", "the email already has an account" do
        schema "$ref" => "#/components/schemas/error"
        let!(:user) { build_user(email: "ana@example.com") }
        let(:body) { { provider: "google", id_token: google_token } }

        run_test! do
          expect(json_body["error"]).to include("code" => "account_link_required", "email" => "ana@example.com")
          expect(user.user_identities).to be_empty
        end
      end

      response "422", "the provider hasn't verified the email" do
        schema "$ref" => "#/components/schemas/error"
        let(:body) { { provider: "google", id_token: google_token(email_verified: false) } }

        run_test! do
          expect(json_error_code).to eq("social_email_unverified")
          expect(User.count).to eq(0)
        end
      end

      response "503", "the provider is not set up or not reachable" do
        schema "$ref" => "#/components/schemas/error"
        let(:body) { { provider: "facebook", id_token: "x" } }

        run_test! { expect(json_error_code).to eq("social_provider_unavailable") }
      end
    end
  end

  it "finds the same player again, even after their Google email changes" do
    sign_in_with("google", google_token)
    id = json_data["user"]["id"]

    sign_in_with("google", google_token(email: "new@example.com", aud: "ios-client"))

    expect(json_data["user"]["id"]).to eq(id)
    expect(User.count).to eq(1)
  end

  it "refuses tokens for another app, another issuer, expired or signed by someone else" do
    [ google_token(aud: "someone-else"), google_token(iss: "https://evil.example"), google_token(exp: 1.minute.ago.to_i),
      google_token(key: OpenSSL::PKey::RSA.new(2048)), apple_token,
      JWT.encode({ sub: "g-1", aud: "web-client", iss: "https://accounts.google.com" }, nil, "none") ].each do |token|
      sign_in_with("google", token)
      expect(response).to have_http_status(:unauthorized)
      expect(json_error_code).to eq("invalid_social_token")
    end
    expect(User.count).to eq(0)
  end

  it "answers 503 when the provider's keys can't be fetched" do
    allow(key_response).to receive(:code).and_return("500")

    sign_in_with("google", google_token)

    expect(response).to have_http_status(:service_unavailable)
  end

  it "fills in a name when Google has only one" do
    sign_in_with("google", google_token(family_name: nil))

    expect(response).to have_http_status(:created)
    expect(User.last).to have_attributes(first_name: "Ana", last_name: /\A\d{4}\z/)
  end

  describe "an account that already has the email" do
    let!(:user) { build_user(email: "ana@example.com", password: "secret123", password_confirmation: "secret123") }

    it "is connected once its password is given, then needs no password" do
      sign_in_with("google", google_token, password: "secret123")
      expect(json_data["user"]["id"]).to eq(user.id)

      sign_in_with("google", google_token)
      expect(json_data["user"]["id"]).to eq(user.id)
    end

    it "forgets earlier wrong passwords once connected" do
      sign_in_with("google", google_token, password: "nope")
      expect(user.reload.failed_attempts).to eq(1)

      sign_in_with("google", google_token, password: "secret123")
      expect(user.reload.failed_attempts).to eq(0)
    end

    it "counts wrong passwords towards the lock" do
      user.update_columns(failed_attempts: Devise.maximum_attempts - 2)

      sign_in_with("google", google_token, password: "nope")
      expect(json_error_code).to eq("invalid_credentials")

      sign_in_with("google", google_token, password: "nope")
      expect(json_error_code).to eq("account_locked")
      expect(user.user_identities).to be_empty
    end
  end

  it "keeps a locked account out, such as one being deleted" do
    sign_in_with("google", google_token)
    User.last.lock_access!(send_instructions: false)

    sign_in_with("google", google_token)

    expect(json_error_code).to eq("account_locked")
  end

  it "removes the connection with the account" do
    sign_in_with("google", google_token)

    expect { Accounts::Deletion.call(User.last) }.to change(UserIdentity, :count).by(-1)
  end

  describe "Apple" do
    it "takes the name from the app and checks the nonce" do
      sign_in_with("apple", apple_token, nonce: "raw-nonce", first_name: "Bia", last_name: "Souza")

      expect(response).to have_http_status(:created)
      expect(User.last).to have_attributes(first_name: "Bia", last_name: "Souza")
    end

    it "refuses a missing or different nonce" do
      sign_in_with("apple", apple_token)
      expect(json_error_code).to eq("invalid_social_token")

      sign_in_with("apple", apple_token, nonce: "other")
      expect(json_error_code).to eq("invalid_social_token")

      sign_in_with("apple", apple_token(nonce: nil), nonce: "raw-nonce")
      expect(json_error_code).to eq("invalid_social_token")
    end
  end

  it "lists in /config only the providers that are set up" do
    ENV["APPLE_CLIENT_IDS"] = ""

    get "/api/v1/config"

    expect(json_data["social_providers"]).to eq([ "google" ])
  end
end
