# frozen_string_literal: true

# A season as it is advertised: the page at /season-<number> and the banner on
# the landing page. Defined in config/campaign_seasons.yml rather than in the
# database so a campaign can go live before the season is imported.
class CampaignSeason
  TIME_ZONE = "America/Sao_Paulo"

  # Coins are left out: they are on every level and say little about a season.
  SHOWCASED_REWARDS = %w[cosmetic title badge theme].freeze

  attr_reader :number, :starts_on, :ends_on

  class << self
    def all
      @all ||= config[:seasons].map { |attributes| new(**attributes) }
    end

    def featured = find(config[:featured])

    def find(number) = all.find { |season| season.number == number.to_i }

    private

    def config = @config ||= Rails.application.config_for(:campaign_seasons)
  end

  def initialize(number:, starts_on:, ends_on:)
    @number = number
    @starts_on = Date.iso8601(starts_on)
    @ends_on = Date.iso8601(ends_on)
  end

  def slug = "season-#{number}"

  def name = text(:name)
  def slogan = text(:slogan)
  def description = text(:description)
  def image_alt = text(:image_alt)
  def challenges_title = text(:challenges_title)
  def cosmetics_body = text(:cosmetics_body)
  def cta_title = text(:cta_title)

  def status(today: Time.current.in_time_zone(TIME_ZONE).to_date)
    return :upcoming if today < starts_on

    today > ends_on ? :ended : :active
  end

  # The in-game season being advertised, or nil until it has been imported.
  def game_season
    return if Features.disabled?(:seasons)

    Season.browsable.where(starts_at: starts_on.all_day, ends_at: ends_on.all_day).order(:id).last
  end

  private

  def text(key) = I18n.t("landing.campaigns.season_#{number}.#{key}")
end
