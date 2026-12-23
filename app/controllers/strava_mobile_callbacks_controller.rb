# frozen_string_literal: true

# Where Strava sends a player who links Strava from the mobile app. Strava only
# redirects to the callback domain set on its app (this site), so this page
# hands the result over to the app's URL scheme, which the app's auth session
# is waiting for. The app then posts `code` and `state` to
# /api/v1/strava/callback, where the code is exchanged and the state checked.
#
# It runs in a fresh in-app browser tab: no sign-in, no session, no locale
# detection. It neither exchanges the code nor reads the state; it only
# forwards them. The destination is a constant, so it can't be turned into an
# open redirect.
class StravaMobileCallbacksController < ActionController::Base
  APP_CALLBACK_URL = "brokenwheels://strava-callback"
  FORWARDED_PARAMS = %w[code state scope error].freeze

  def show
    response.headers["Cache-Control"] = "no-store"
    # The page URL carries the code: keep it out of any Referer header.
    response.headers["Referrer-Policy"] = "no-referrer"

    redirect_to app_callback_url, allow_other_host: true
    # Shown only by a browser that renders the body of a redirect it can't
    # follow, so the player still has a way back into the app.
    self.response_body = fallback_page
    response.content_type = "text/html; charset=utf-8"
  end

  private

  # Only Strava's own params, URL-encoded, in a fixed order; nested or
  # repeated values are dropped.
  def app_callback_url
    @app_callback_url ||= begin
      pairs = FORWARDED_PARAMS.filter_map do |name|
        value = request.query_parameters[name]
        [ name, value ] if value.is_a?(String)
      end
      pairs.empty? ? APP_CALLBACK_URL : "#{APP_CALLBACK_URL}?#{URI.encode_www_form(pairs)}"
    end
  end

  def fallback_page
    href = ERB::Util.html_escape(app_callback_url)
    <<~HTML
      <!DOCTYPE html>
      <html>
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1">
          <title>Broken Wheels</title>
        </head>
        <body style="font-family: system-ui, sans-serif; text-align: center; padding: 3rem 1rem;">
          <p><a href="#{href}">Open Broken Wheels</a></p>
        </body>
      </html>
    HTML
  end
end
