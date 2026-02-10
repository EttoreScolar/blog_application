require "test_helper"

class LandAuctionSearchTest < ActiveSupport::TestCase
  test "aggregates listings from multiple sites and filters by max price" do
    requested_urls = []

    service = LandAuctionSearch.new(
      query: "parcel",
      max_price: 2000,
      zip: "",
      html_fetcher: lambda { |url|
        requested_urls << url

        case url
        when /publicsurplus\.com/
          public_surplus_html
        when /ebay\.com/
          ebay_html
        when /bid4assets\.com/
          bid4assets_html
        else
          raise "unexpected url: #{url}"
        end
      }
    )

    listings = service.call

    assert_equal 3, listings.size
    assert_equal ["PublicSurplus", "eBay", "Bid4Assets"], listings.map(&:source)
    assert_equal [1055.0, 1800.0, nil], listings.map(&:price)
    assert_includes requested_urls.join(" "), "publicsurplus.com"
    assert_includes requested_urls.join(" "), "ebay.com"
    assert_includes requested_urls.join(" "), "bid4assets.com"
  end

  test "continues when one source fails" do
    service = LandAuctionSearch.new(
      query: "parcel",
      max_price: 3000,
      zip: "",
      html_fetcher: lambda { |url|
        case url
        when /publicsurplus\.com/
          public_surplus_html
        when /ebay\.com/
          raise StandardError, "temporary network issue"
        when /bid4assets\.com/
          bid4assets_html
        else
          raise "unexpected url: #{url}"
        end
      }
    )

    listings = service.call

    assert_equal 2, listings.size
    assert_equal ["PublicSurplus", "Bid4Assets"], listings.map(&:source)
  end

  private

  def public_surplus_html
    <<~HTML
      <html>
        <body>
          <div class="auction-item" id="3883974searchGrid">
            <div class="auction-item-img">
              <a href="/sms/auction/view?auc=3883974">
                <img src="https://images.example.com/public-surplus-1.jpg" alt="View Images" />
              </a>
              <span class="auction-item-state">MN</span>
            </div>
            <div class="auction-item-body px-0">
              <h6 class="w-100 card-title ps-card-feat__body--title ps-1 mb-2">
                <a href="/sms/auction/view?auc=3883974" title="#3883974 - Parcel 1 PIN#14-403-0010">
                  #3883974 - Parcel 1 PIN#14-403-0010
                </a>
              </h6>
              <div class="w-100 ps-card__body--children px-1">
                Price:
                <b id="val_3883974searchGrid">$1,055.00</b>
                <div class="fw-bold">
                  <div id="timeLeft3883974searchGrid" class="d-inline w-100 auction-time_left">
                    <span id="timeLeftValue3883974searchGrid">22 hours 37 mins</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </body>
      </html>
    HTML
  end

  def ebay_html
    <<~HTML
      <html>
        <body>
          <ul class="srp-results">
            <li class="s-item">
              <a class="s-item__link" href="https://www.ebay.com/itm/111">
                <h3 class="s-item__title">Land Parcel Auction in Arizona</h3>
              </a>
              <span class="s-item__price">US $1,800.00</span>
              <span class="s-item__location">Located in: Phoenix, AZ</span>
              <span class="s-item__time-left">2d 4h left</span>
              <img class="s-item__image-img" src="https://images.example.com/ebay-1.jpg" />
            </li>
            <li class="s-item">
              <a class="s-item__link" href="https://www.ebay.com/itm/222">
                <h3 class="s-item__title">Land Parcel Auction in Nevada</h3>
              </a>
              <span class="s-item__price">US $5,000.00</span>
            </li>
          </ul>
        </body>
      </html>
    HTML
  end

  def bid4assets_html
    <<~HTML
      <html>
        <body>
          <script>
            var featuredItems = [{"SmallImageUrlSsl":"https://images.example.com/bid4assets-1.jpg","LinkUrl":"/auction/1260403","PropertyInfo":"County Parcel Tax Sale - Lot 9, FL"}];
          </script>
        </body>
      </html>
    HTML
  end
end
