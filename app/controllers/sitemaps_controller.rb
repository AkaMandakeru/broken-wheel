# frozen_string_literal: true

class SitemapsController < ApplicationController
  helper LandingHelper
  skip_before_action :set_locale

  def show
    @paths = [ root_path, *CampaignSeason.all.map { |season| campaign_season_path(season.number) } ]
    expires_in 1.hour, public: true
  end

  private

  def allow_browser(**) = nil
end
