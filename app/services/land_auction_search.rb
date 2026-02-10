# frozen_string_literal: true

require "json"
require "net/http"
require "nokogiri"
require "uri"

class LandAuctionSearch
  Listing = Struct.new(
    :title,
    :price,
    :location,
    :time_left,
    :link,
    :image_url,
    :source,
    keyword_init: true
  )

  DEFAULT_MAX_PRICE = 50_000
  DEFAULT_ZIP = ""
  DEFAULT_LIMIT = 30
  LAND_KEYWORDS = /(land|lot|parcel|acre|real estate|property|tax sale|foreclosure)/i
  USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 " \
               "(KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36".freeze

  def initialize(query:, max_price:, zip:, limit: DEFAULT_LIMIT, html_fetcher: nil)
    @query = query.to_s.strip
    @max_price = normalize_max_price(max_price)
    @zip = zip.to_s.strip
    @limit = [limit.to_i, 1].max
    @html_fetcher = html_fetcher
  end

  def call
    listings = []
    listings.concat(fetch_with_fallback("PublicSurplus") { fetch_public_surplus })
    listings.concat(fetch_with_fallback("eBay") { fetch_ebay })
    listings.concat(fetch_with_fallback("Bid4Assets") { fetch_bid4assets })

    listings
      .uniq { |listing| listing.link }
      .sort_by { |listing| [listing.price.nil? ? 1 : 0, listing.price || Float::INFINITY, listing.source, listing.title] }
      .first(@limit)
  end

  private

  def fetch_with_fallback(source_name)
    yield
  rescue StandardError => e
    Rails.logger.warn("LandAuctionSearch source #{source_name} failed: #{e.class} - #{e.message}")
    []
  end

  def fetch_public_surplus
    uri = URI("https://www.publicsurplus.com/sms/browse/search")
    uri.query = URI.encode_www_form(
      posting: "y",
      catId: 15,
      keyWord: @query.presence || "land",
      page: 0
    )

    document = Nokogiri::HTML(fetch_page(uri.to_s))

    document.css(".auction-item").filter_map do |item|
      title_link = item.at_css(".card-title a")
      title = title_link&.text.to_s.squish
      link = normalize_link(title_link&.[]("href"), "https://www.publicsurplus.com")
      price = parse_price(item.at_css(".ps-card__body--children b")&.text.to_s)
      location = item.at_css(".auction-item-state")&.text.to_s.squish.presence || "Estados Unidos"
      time_left = item.at_css('span[id^="timeLeftValue"]')&.text.to_s.squish.presence
      image_url = item.at_css(".auction-item-img img")&.[]("src").to_s

      build_listing(
        title: title,
        price: price,
        location: location,
        time_left: time_left,
        link: link,
        image_url: image_url,
        source: "PublicSurplus"
      )
    end
  end

  def fetch_ebay
    terms = [@query.presence, "land auction"].compact.join(" ")
    uri = URI("https://www.ebay.com/sch/i.html")
    uri.query = URI.encode_www_form(
      _nkw: terms,
      LH_Auction: 1,
      _sacat: 15841
    )

    document = Nokogiri::HTML(fetch_page(uri.to_s))

    document.css("li.s-item").filter_map do |item|
      title = item.at_css(".s-item__title")&.text.to_s.squish
      next if title.blank? || title.include?("Shop on eBay")

      link = item.at_css("a.s-item__link")&.[]("href").to_s
      price = parse_price(item.at_css(".s-item__price")&.text.to_s)
      location = item.at_css(".s-item__location")&.text.to_s.squish.presence || "eBay"
      time_left = item.at_css(".s-item__time-left")&.text.to_s.squish.presence
      image_url = item.at_css(".s-item__image-img")&.[]("src").to_s

      build_listing(
        title: title,
        price: price,
        location: location,
        time_left: time_left,
        link: link,
        image_url: image_url,
        source: "eBay"
      )
    end
  end

  def fetch_bid4assets
    html = fetch_page("https://www.bid4assets.com/")
    featured_items_raw = html[/var\s+featuredItems\s*=\s*(\[[\s\S]*?\]);/, 1]
    return [] if featured_items_raw.blank?

    featured_items = JSON.parse(featured_items_raw)

    featured_items.filter_map do |item|
      title = item["PropertyInfo"].presence || item["AltText"].to_s.squish
      link = normalize_link(item["LinkUrl"], "https://www.bid4assets.com")
      image_url = item["SmallImageUrlSsl"].presence || item["SmallImageUrl"].to_s
      location = title[/,\s*([A-Z]{2})\b/, 1].presence || "Estados Unidos"

      build_listing(
        title: title,
        price: nil,
        location: location,
        time_left: nil,
        link: link,
        image_url: image_url,
        source: "Bid4Assets"
      )
    end
  end

  def build_listing(title:, price:, location:, time_left:, link:, image_url:, source:)
    normalized_title = title.to_s.squish
    return if normalized_title.blank? || link.blank?
    return if @query.present? && !normalized_title.downcase.include?(@query.downcase)
    return if @query.blank? && !normalized_title.match?(LAND_KEYWORDS)
    return if price && price > @max_price

    Listing.new(
      title: normalized_title,
      price: price,
      location: location,
      time_left: time_left,
      link: link,
      image_url: image_url,
      source: source
    )
  end

  def fetch_page(url)
    @html_fetcher ? @html_fetcher.call(url) : fetch_html(url)
  end

  def fetch_html(url, redirects_remaining = 3)
    uri = URI(url)
    request = Net::HTTP::Get.new(uri)
    request["User-Agent"] = USER_AGENT
    request["Accept-Language"] = "en-US,en;q=0.9"

    response = Net::HTTP.start(
      uri.host,
      uri.port,
      use_ssl: uri.scheme == "https",
      read_timeout: 12,
      open_timeout: 8
    ) do |http|
      http.request(request)
    end

    case response
    when Net::HTTPSuccess
      response.body
    when Net::HTTPRedirection
      raise "Too many redirects while requesting listings" if redirects_remaining.zero?

      next_url = URI.join(url, response["location"]).to_s
      fetch_html(next_url, redirects_remaining - 1)
    else
      raise "Request failed with status #{response.code}"
    end
  end

  def normalize_link(link, base_url = nil)
    return "" if link.blank?
    return link if link.start_with?("http://", "https://")
    return link if base_url.blank?

    URI.join(base_url, link).to_s
  end

  def parse_price(price_text)
    first_number = price_text.to_s.scan(/\d[\d,.]*/).first
    return nil if first_number.blank?

    normalized = first_number.delete(",")
    value = normalized.to_f
    value.positive? ? value : nil
  end

  def normalize_max_price(raw_value)
    value = raw_value.to_i
    value.positive? ? value : DEFAULT_MAX_PRICE
  end
end
