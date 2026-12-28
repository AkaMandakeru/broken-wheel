xml.instruct!
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9", "xmlns:xhtml": "http://www.w3.org/1999/xhtml" do
  @paths.each do |path|
    xml.url do
      xml.loc landing_canonical_url(path, locale: :pt)
      I18n.available_locales.each do |locale|
        xml.xhtml :link, rel: "alternate", hreflang: locale, href: landing_canonical_url(path, locale: locale)
      end
    end
  end
end
