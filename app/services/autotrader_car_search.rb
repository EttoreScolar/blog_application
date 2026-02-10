# frozen_string_literal: true

require "json"
require "net/http"
require "nokogiri"
require "uri"

class AutotraderCarSearch
  Listing = Struct.new(
    :title,
    :price,
    :location,
    :mileage,
    :link,
    :image_url,
    keyword_init: true
  )

  DEFAULT_MAX_PRICE = 10_000
  DEFAULT_ZIP = "43085"
  DEFAULT_LIMIT = 20
  USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 " \
               "(KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36".freeze
  BASE_URL = "https://www.autotrader.com/cars-for-sale/all-cars/cars-under-%{max_price}".freeze

  def initialize(query:, max_price:, zip:, limit: DEFAULT_LIMIT, html_fetcher: nil)
    @query = query.to_s.strip
    @max_price = normalize_max_price(max_price)
    @zip = zip.to_s.strip.presence || DEFAULT_ZIP
    @limit = [limit.to_i, 1].max
    @html_fetcher = html_fetcher
  end

  def call
    html = @html_fetcher ? @html_fetcher.call(search_url) : fetch_html(search_url)

    parse_listings(html)
      .sort_by(&:price)
      .first(@limit)
  rescue StandardError => e
    Rails.logger.warn("AutotraderCarSearch failed: #{e.class} - #{e.message}")
    []
  end

  private

  def search_url
    uri = URI(format(BASE_URL, max_price: @max_price))
    params = { zip: @zip, searchRadius: 0 }
    params[:searchText] = @query if @query.present?
    uri.query = URI.encode_www_form(params)
    uri.to_s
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
      raise "Autotrader request failed with status #{response.code}"
    end
  end

  def parse_listings(html)
    document = Nokogiri::HTML(html)
    scripts = document.css('script[data-cmp="lstgSchema"]')

    scripts.filter_map do |script|
      data = JSON.parse(script.text)
      build_listing(data)
    rescue JSON::ParserError
      nil
    end
  end

  def build_listing(data)
    title = data["name"].to_s.strip
    price = data.dig("offers", "price").to_f

    return if title.blank? || price.zero? || price > @max_price
    return if @query.present? && !title.downcase.include?(@query.downcase)

    location = [
      data.dig("offers", "seller", "address", "addressLocality"),
      data.dig("offers", "seller", "address", "addressRegion")
    ].compact.join(", ").presence || "Localizacao nao informada"

    mileage = data.dig("mileageFromOdometer", "value").to_s.strip.presence
    link = normalize_link(data.dig("offers", "url") || data["url"])

    Listing.new(
      title: title,
      price: price,
      location: location,
      mileage: mileage,
      link: link,
      image_url: data["image"].to_s
    )
  end

  def normalize_link(link)
    return "" if link.blank?
    return link if link.start_with?("http://", "https://")

    URI.join("https://www.autotrader.com", link).to_s
  end

  def normalize_max_price(raw_value)
    value = raw_value.to_i
    value.positive? ? value : DEFAULT_MAX_PRICE
  end
end
