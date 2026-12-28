# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Season campaign page", type: :request do
  def import_january(**overrides)
    build_season(name: "January", status: "upcoming", starts_at: Date.new(2027, 1, 1), ends_at: Date.new(2027, 1, 31), **overrides)
  end

  it "presents the season before it has been imported" do
    get "/season-1", params: { locale: "pt" }

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Recomeço em movimento", "1 a 31 de janeiro de 2027", I18n.t("landing.campaign_page.pending", locale: :pt))
  end

  it "shows the game's own challenges and rewards once it has been" do
    season = import_january
    challenge = build_challenge(key: "january_40k", requirements: [ { metric: "distance_km", target: 40 } ],
                                starts_at: Date.new(2027, 1, 1), ends_at: Date.new(2027, 1, 31))
    season.season_challenges.create!(challenge: challenge, category: "monthly", xp_reward: 400)
    season.season_rewards.create!(level: 3, track: "premium", reward_type: "cosmetic", reward_key: "dawn", name: "Background Aurora")
    season.season_rewards.create!(level: 2, track: "free", reward_type: "coins", reward_key: "coins", coins: 150)

    get "/season-1", params: { locale: "pt" }

    expect(response.body).to include("January 40k", "+400 XP", "Background Aurora", "Nível 3 · Premium")
    expect(response.body).not_to include("150 moedas")
    expect(response.body).not_to include(I18n.t("landing.campaign_page.pending", locale: :pt))
  end

  it "does not borrow a season from other dates" do
    import_january(starts_at: Date.new(2026, 12, 1), ends_at: Date.new(2026, 12, 31))
    expect(CampaignSeason.find(1).game_season).to be_nil
  end

  it "is a 404 for a season that is not advertised" do
    get "/season-99"
    expect(response).to have_http_status(:not_found)
  end

  it "knows whether the season is coming, on or over" do
    statuses = [ [ 2026, 12, 31 ], [ 2027, 1, 1 ], [ 2027, 1, 31 ], [ 2027, 2, 1 ] ].map { |day| CampaignSeason.find(1).status(today: Date.new(*day)) }
    expect(statuses).to eq(%i[upcoming active active ended])
  end
end
