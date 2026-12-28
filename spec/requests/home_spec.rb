# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Landing page", type: :request do
  let(:play_url) { "https://play.google.com/store/apps/details?id=example.app" }

  def page = Nokogiri::HTML(response.body)
  def play_links = page.css("a[data-track=play_store_click]")

  it "opens in Portuguese for a visitor who gives no hint, such as a link preview" do
    get root_path

    expect(response).to have_http_status(:ok)
    expect(page.at_css("h1").text.squish).to eq("2027 começa em movimento!")
    expect(page.at_css("html")["lang"]).to eq("pt-BR")
  end

  it "opens in English for an English browser, and remembers a language picked in the URL" do
    get root_path, headers: { "Accept-Language" => "en-US" }
    expect(page.at_css("h1").text).to include("starts in motion")

    get root_path(locale: "pt")
    get campaign_season_path(1), headers: { "Accept-Language" => "en-US" }
    expect(response.body).to include("Recomeço em movimento")
  end

  it "says there is no iOS app yet, by both download buttons and in the FAQ" do
    get root_path

    expect(page.css("section").first.text).to include("Ainda não temos app para iOS")
    expect(page.text).to include(I18n.t("landing.cta.ios_note", locale: :pt))
    expect(page.at_css("#faq").text).to include("Existe aplicativo para iPhone (iOS)?")
  end

  it "has the same texts in both languages" do
    keys = ->(value, path = "") { value.is_a?(Hash) ? value.flat_map { |key, child| keys.(child, "#{path}.#{key}") } : [ [ path, Array(value).size ] ] }

    expect(keys.(I18n.t("landing", locale: :en))).to match_array(keys.(I18n.t("landing", locale: :pt)))
  end

  it "lets in the older WebViews the app itself refuses" do
    old = "Mozilla/5.0 (Linux; Android 9; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/80.0.3987.99 Mobile Safari/537.36"
    get root_path, headers: { "User-Agent" => old }
    expect(response).to have_http_status(:ok)
  end

  it "sends signed-in players to their season" do
    season = build_season
    sign_in build_user
    get root_path
    expect(response).to redirect_to(season_path(season))
  end

  it "keeps every in-page link pointing at a section that exists" do
    [ root_path, new_user_session_path ].each do |path|
      get path
      (@anchors ||= []).concat(page_anchors)
    end
    get root_path
    expect(@anchors.uniq).to be_present.and all(satisfy { |id| page.at_css("[id='#{id}']") })
  end

  def page_anchors
    Nokogiri::HTML(response.body).css("a[href*='#']").map { |link| link["href"].split("#").last }.compact_blank
  end

  describe "Google Play links" do
    it "are disabled, not dead, until the URL is configured" do
      allow(LandingConfig).to receive(:play_store_url).and_return(nil)
      get root_path

      expect(play_links).to be_empty
      expect(page.css("a[aria-disabled=true]")).to be_present.and all(satisfy { |link| link["href"].nil? })
    end

    it "hand the campaign to Google Play, so installs can be attributed" do
      allow(LandingConfig).to receive(:play_store_url).and_return(play_url)
      get root_path, params: { utm_source: "instagram", utm_campaign: "jan 27", other: "x" }

      query = Rack::Utils.parse_query(URI(play_links.first["href"]).query)
      expect(query["id"]).to eq("example.app")
      expect(Rack::Utils.parse_query(query["referrer"])).to eq("utm_source" => "instagram", "utm_campaign" => "jan 27")
    end
  end

  it "carries the campaign to the season page and back" do
    get root_path, params: { utm_source: "instagram" }
    expect(page.at_css("a[data-track=season_cta_click]")["href"]).to eq("/season-1?utm_source=instagram")

    get "/season-1", params: { utm_source: "instagram" }
    expect(page.at_css("header a")["href"]).to eq("/?utm_source=instagram")
  end

  it "loads third-party tags, and asks for consent, only when one is configured" do
    get root_path
    expect(page.at_css("#consent")).to be_nil

    allow(LandingConfig).to receive(:meta_pixel_id).and_return("test-pixel")
    get root_path
    expect(page.at_css("#consent")).to be_present
    expect(page.at_css("body")["data-pixel-id"]).to eq("test-pixel")
    expect(response.body).not_to include("facebook.net")
  end

  it "describes itself to search engines without the campaign parameters" do
    get root_path, params: { utm_source: "instagram" }

    expect(page.at_css("link[rel=canonical]")["href"]).to end_with("example.com/")
    expect(page.at_css("meta[property='og:image']")["content"]).to match(%r{\Ahttps?://.+home.*\.jpg\z})
    graph = JSON.parse(page.at_css("script[type='application/ld+json']").text)["@graph"]
    expect(graph.pluck("@type")).to eq(%w[Organization MobileApplication FAQPage])
  end

  it "shows a placeholder for each app screen without a screenshot" do
    allow_any_instance_of(LandingHelper).to receive(:landing_screenshot).and_return(nil)
    get root_path
    expect(page.css("[data-placeholder]").pluck("data-placeholder")).to eq(LandingHelper::SCREENSHOTS.keys.map(&:to_s))
  end

  it "shows the real app screens" do
    get root_path
    expect(page.css("[data-placeholder]")).to be_empty
    expect(page.css("#app img").pluck("src")).to match(LandingHelper::SCREENSHOTS.keys.map { |key| a_string_including(key.to_s) })
  end

  it "lists the public pages in the sitemap" do
    get "/sitemap.xml"
    expect(response.media_type).to eq("application/xml")
    expect(Nokogiri::XML(response.body).remove_namespaces!.xpath("//loc").map(&:text)).to match([ end_with("/"), end_with("/season-1") ])
  end
end
