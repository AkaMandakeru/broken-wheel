# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Landing events", type: :request do
  let(:visit) { SecureRandom.uuid }

  it "records the event with its campaign, and nothing it was not asked for" do
    post landing_events_path, params: { event: "play_store_click", visit_id: visit, placement: "hero",
                                        utm_source: "instagram", utm_term: "x" * 500, email: "ana@example.com" }

    expect(response).to have_http_status(:no_content)
    expect(AnalyticsEvent.last).to have_attributes(
      event_name: "play_store_click", user: nil,
      properties: { "visit_id" => visit, "placement" => "hero", "utm_source" => "instagram", "utm_term" => "x" * 200 }
    )
  end

  it "refuses events it does not know" do
    expect { post landing_events_path, params: { event: "season_joined" } }.not_to change(AnalyticsEvent, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "replaces a visit id that is not one" do
    post landing_events_path, params: { event: "landing_page_view", visit_id: "ana@example.com" }
    expect(AnalyticsEvent.last.properties["visit_id"]).to match(/\A[0-9a-f-]{36}\z/)
  end

  it "sends PostHog an event with no person behind it" do
    client = double(capture: true)
    stub_const("POSTHOG_CLIENT", client)
    post landing_events_path, params: { event: "landing_page_view", visit_id: visit }
    expect(client).to have_received(:capture).with(hash_including(distinct_id: visit, properties: hash_including("$process_person_profile" => false)))
  end
end
