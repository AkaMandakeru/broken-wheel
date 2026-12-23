# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Strava mobile callback", type: :request do
  let(:app_callback) { "brokenwheels://strava-callback" }

  def forwarded_params
    Rack::Utils.parse_query(URI.parse(response.location).query)
  end

  it "hands Strava's code, state and scope over to the app" do
    get "/auth/strava_mobile_callback", params: { code: "abc123", state: "signed--state==", scope: "read,activity:read_all" }

    expect(response).to have_http_status(:found)
    expect(response.location).to eq("#{app_callback}?code=abc123&state=signed--state%3D%3D&scope=read%2Cactivity%3Aread_all")
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.headers["Referrer-Policy"]).to eq("no-referrer")
  end

  it "hands over the error when the player declined" do
    get "/auth/strava_mobile_callback", params: { error: "access_denied", state: "s" }

    expect(response.location).to start_with("#{app_callback}?")
    expect(forwarded_params).to eq("state" => "s", "error" => "access_denied")
  end

  it "drops every other param" do
    get "/auth/strava_mobile_callback", params: { code: "abc", foo: "bar", "state[]" => "x" }

    expect(forwarded_params).to eq("code" => "abc")
  end

  it "ignores attempts to change where it sends the player" do
    get "/auth/strava_mobile_callback",
        params: { code: "abc", redirect_uri: "https://evil.example", return_to: "//evil.example", host: "evil.example" },
        headers: { "Host" => "evil.example" }

    expect(response.location).to eq("#{app_callback}?code=abc")
  end

  it "still answers with the bare app URL without any params" do
    get "/auth/strava_mobile_callback"

    expect(response.location).to eq(app_callback)
  end

  it "needs no sign-in, sets no session and does not touch the player's Strava link" do
    expect(Strava::OAuth::Client).not_to receive(:new)

    get "/auth/strava_mobile_callback", params: { code: "abc", state: "s" }

    expect(response).to have_http_status(:found)
    expect(response.cookies).to be_empty
  end

  it "includes a link back to the app in case the redirect doesn't open it" do
    get "/auth/strava_mobile_callback", params: { code: "a&b", state: "<s>" }

    expect(response.media_type).to eq("text/html")
    expect(response.body).to include(%(<a href="#{app_callback}?code=a%26b&amp;state=%3Cs%3E">Open Broken Wheels</a>))
  end
end
