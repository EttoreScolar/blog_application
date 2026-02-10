class PagesController < ApplicationController
  DEFAULT_MAX_PRICE = LandAuctionSearch::DEFAULT_MAX_PRICE
  DEFAULT_ZIP = LandAuctionSearch::DEFAULT_ZIP

  def home
    @search_submitted = params[:search].present?
    @query = params[:query].to_s.strip
    @max_price = sanitize_max_price(params[:max_price])
    @zip = params[:zip].to_s.strip.presence || DEFAULT_ZIP
    @auctions = []

    return unless @search_submitted

    @auctions = LandAuctionSearch.new(
      query: @query,
      max_price: @max_price,
      zip: @zip
    ).call
  end

  def about
  end

  private

  def sanitize_max_price(raw_value)
    value = raw_value.to_i
    value.positive? ? value : DEFAULT_MAX_PRICE
  end
end
