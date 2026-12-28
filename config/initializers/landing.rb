# frozen_string_literal: true

# Without PLAY_STORE_URL every download button on the landing page is disabled.
# Say so at boot: a paid campaign pointing at dead buttons is an expensive way
# to find out.
Rails.application.config.after_initialize do
  if Rails.env.production? && LandingConfig.play_store_url.nil?
    Rails.logger.warn("Landing page: PLAY_STORE_URL is not set — the Google Play buttons are disabled.")
  end
end
