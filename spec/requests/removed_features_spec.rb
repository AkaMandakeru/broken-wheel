# frozen_string_literal: true

require "rails_helper"

# The standalone challenges, their timelines and the season's activity feed
# were removed: players only see their own activity.
RSpec.describe "Removed features", type: :request do
  let(:user) { build_user }
  let(:season) { build_season }

  it "sends old challenge links to the seasons" do
    %w[/challenges /challenges/12 /challenges/12/timeline].each do |path|
      get path
      expect(response).to redirect_to("/seasons")
    end
  end

  it "no longer serves them over the API" do
    [ "challenges", "challenges/1", "challenges/1/timeline", "seasons/#{season.id}/activities" ].each do |path|
      get "/api/v1/#{path}", headers: api_headers(user)
      expect(response).to have_http_status(:not_found), path
    end
  end

  it "keeps other players' activity off the season page" do
    season.season_activities.create!(user: build_user(first_name: "Zuleika"), kind: "level_up", metadata: { "level" => 7 })
    sign_in user

    get season_path(season)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Zuleika")
  end

  it "shows how many are going to an event, but not who or their results" do
    allow(PushNotifier).to receive(:broadcast)
    event = Event.create!(title: "City 10k", sport: "run", status: "completed", event_date: 1.day.ago)
    runner = build_user(first_name: "Zuleika")
    workout = build_workout(runner, date: Date.yesterday, km: 13.7, minutes: 61)
    runner.event_participations.create!(event: event, workout: workout)

    [ nil, user ].each do |viewer|
      sign_in viewer if viewer
      get event_path(event)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t("events.show.going_count", count: 1))
      expect(response.body).not_to include("Zuleika")
      expect(response.body).not_to include("13.7")
    end
  end

  it "saves the profile without touching the sports picked before" do
    user.update_column(:sports, %w[run bike])
    sign_in user

    patch profile_path, params: { user: { nickname: "ana" } }

    expect(user.reload).to have_attributes(nickname: "ana", sports: %w[run bike])
  end
end
