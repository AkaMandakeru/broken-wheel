# frozen_string_literal: true

# What the public campaign pages share: a light layout of their own, and no
# hoops for a visitor who has just tapped an ad.
module LandingPage
  extend ActiveSupport::Concern

  included do
    layout "landing"
    helper LandingHelper
    skip_before_action :authenticate_user!, raise: false
  end

  private

  # The app turns old browsers away with a 406. Instagram opens links in the
  # phone's WebView, and these pages work without modern features, so everyone
  # gets in.
  def allow_browser(**) = nil

  # A language chosen in the URL sticks for the rest of the visit.
  def set_locale
    super
    session[:locale] = I18n.locale if params[:locale].present?
  end

  # A Portuguese phone is answered without waiting for the IP lookup. Crawlers
  # send neither a language nor a Brazilian address, and the campaign is in
  # Portuguese, so that is what they index and preview.
  def detect_user_locale
    from_browser = locale_from_accept_language
    return from_browser if from_browser == :pt

    locale_from_ip || from_browser || :pt
  end
end
