# frozen_string_literal: true

class CampaignSeasonsController < ApplicationController
  include LandingPage

  def show
    @campaign = CampaignSeason.find(params[:number]) or raise ActiveRecord::RecordNotFound

    season = @campaign.game_season
    @challenges = season ? Seasons::Dashboard.new(season).challenges_by_category : {}
    @rewards = season ? showcased_rewards(season) : []
  end

  private

  def showcased_rewards(season)
    season.season_rewards.where(unlock_kind: "level", reward_type: CampaignSeason::SHOWCASED_REWARDS)
  end
end
