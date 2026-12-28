# frozen_string_literal: true

# What the landing pages may report about a visit. Shared by the endpoint that
# records it and the helper that carries the campaign between pages; the helper
# cannot ask the controller, because controllers load the helpers.
module LandingEvent
  NAMES = %w[landing_page_view play_store_click season_page_view season_cta_click].freeze
  UTM_KEYS = %w[utm_source utm_medium utm_campaign utm_content utm_term].freeze
  PROPERTIES = %w[page placement campaign locale].concat(UTM_KEYS).freeze
  MAX_LENGTH = 200

  # Only known keys, only text, and never more than a sensible amount of it.
  def self.clean(params, keys)
    keys.index_with { |key| params[key].first(MAX_LENGTH).presence if params[key].is_a?(String) }.compact
  end
end
