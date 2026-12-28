# frozen_string_literal: true

module LandingHelper
  IMAGES = Rails.root.join("app/assets/images/landing")

  # The app screens in the phone mockups, in order. Each shows its placeholder
  # until landing/screenshots/<key>.webp (or .png, .jpg) exists.
  SCREENSHOTS = {
    season: "layers", weekly_challenges: "calendar-days", monthly_challenges: "calendar-range",
    special_challenges: "sparkles", profile: "chart-column"
  }.freeze

  # --- Links ------------------------------------------------------------------

  # The campaign the visitor came from, to carry along to the next page.
  def utm_params
    @utm_params ||= LandingEvent.clean(request.query_parameters, LandingEvent::UTM_KEYS)
  end

  # Google Play passes `referrer` through to the install, which is what lets
  # the Play Console attribute installs, not just clicks, to the campaign.
  def play_store_href
    return if LandingConfig.play_store_url.nil?

    uri = URI.parse(LandingConfig.play_store_url)
    query = URI.decode_www_form(uri.query.to_s).to_h
    query["referrer"] = utm_params.to_query if utm_params.any?
    uri.query = query.any? ? URI.encode_www_form(query) : nil
    uri.to_s
  end

  # --- SEO --------------------------------------------------------------------

  def landing_base_url
    ENV["APP_HOST"].present? ? "https://#{ENV['APP_HOST']}" : request.base_url
  end

  # Portuguese lives at the bare path, English at ?locale=en. Never with UTMs.
  def landing_canonical_url(path = request.path, locale: I18n.locale)
    "#{landing_base_url}#{path}#{"?locale=#{locale}" unless locale == :pt}"
  end

  def landing_structured_data(*nodes)
    tag.script(json_escape({ "@context": "https://schema.org", "@graph": nodes }.to_json).html_safe, type: "application/ld+json")
  end

  def organization_schema
    { "@type": "Organization", "@id": "#{landing_base_url}/#organization", name: "Broken Wheels", url: landing_base_url,
      logo: "#{landing_base_url}/icon-512.png", sameAs: [ LandingConfig.instagram_url ].compact.presence }.compact
  end

  def app_schema
    { "@type": "MobileApplication", name: "Broken Wheels", operatingSystem: "Android", applicationCategory: "HealthApplication",
      description: t("landing.meta.description"), url: landing_base_url, installUrl: LandingConfig.play_store_url,
      publisher: { "@id": "#{landing_base_url}/#organization" }, offers: { "@type": "Offer", price: "0", priceCurrency: "BRL" } }.compact
  end

  def faq_schema
    { "@type": "FAQPage", mainEntity: t("landing.faq.items").map do |item|
      { "@type": "Question", name: item[:question], acceptedAnswer: { "@type": "Answer", text: item[:answer] } }
    end }
  end

  # --- Pictures ---------------------------------------------------------------

  # Icons are inlined, so they need no request and take the text's colour.
  def landing_icon(name, css: "h-6 w-6")
    svg = (@landing_icons ||= {})[name] ||= IMAGES.join("icons/#{name}.svg").read.sub(/\A<!--.*?-->\s*/m, "")
    svg.sub(/<svg(?:\s+class="[^"]*")?/, %(<svg aria-hidden="true" class="#{ERB::Util.html_escape(css)}")).html_safe
  end

  def landing_screenshot(key)
    %w[webp png jpg].map { |extension| "screenshots/#{key}.#{extension}" }
                    .find { |file| IMAGES.join(file).exist? }
                    &.then { |file| "landing/#{file}" }
  end

  def campaign_dates(campaign)
    t("landing.season.dates", from: campaign.starts_on.day, to: l(campaign.ends_on, format: t("landing.season.date_format")))
  end
end
