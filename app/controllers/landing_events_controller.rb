# frozen_string_literal: true

# Receives the landing pages' events from navigator.sendBeacon (landing.js).
#
# Counted in the browser, not when the page is rendered, so crawlers and link
# previews do not inflate the campaign's numbers.
class LandingEventsController < ApplicationController
  # Public and write-only: it reads nothing from the session, so there is
  # nothing for a forged request to gain.
  skip_forgery_protection
  skip_before_action :set_locale

  # Generous, because a mobile carrier puts many phones behind one address.
  rate_limit to: 300, within: 1.minute

  def create
    return head :unprocessable_content unless LandingEvent::NAMES.include?(params[:event])

    Analytics.track_anonymous(visit_id: visit_id, event: params[:event],
                              properties: LandingEvent.clean(params, LandingEvent::PROPERTIES))
    head :no_content
  end

  private

  def allow_browser(**) = nil

  def visit_id
    params[:visit_id].to_s[/\A[0-9a-f-]{36}\z/] || SecureRandom.uuid
  end
end
