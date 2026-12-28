# frozen_string_literal: true

# Everything about the landing pages that is filled in per environment. Each
# value is nil until its variable is set, and the pages cope with that: a
# missing link is not rendered as a dead one, and no third-party script loads.
# See docs/LANDING_PAGE.md.
module LandingConfig
  module_function

  def play_store_url = ENV["PLAY_STORE_URL"].presence

  def instagram_url = ENV["INSTAGRAM_URL"].presence

  def google_analytics_id = ENV["GOOGLE_ANALYTICS_ID"].presence

  def meta_pixel_id = ENV["META_PIXEL_ID"].presence

  # Third-party tags need the visitor's consent; our own events do not use them.
  def third_party_tracking? = [ google_analytics_id, meta_pixel_id ].any?
end
