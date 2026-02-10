require "test_helper"

class AutotraderCarSearchTest < ActiveSupport::TestCase
  test "parses listings and filters by price and query" do
    requested_url = nil
    service = AutotraderCarSearch.new(
      query: "civic",
      max_price: "10000",
      zip: "43085",
      html_fetcher: lambda { |url|
        requested_url = url
        sample_html
      }
    )

    listings = service.call

    assert_includes requested_url, "cars-under-10000"
    assert_includes requested_url, "searchText=civic"
    assert_equal 2, listings.size
    assert_equal [8700.0, 9200.0], listings.map(&:price)
    assert_equal "Used 2012 Honda Civic LX", listings.first.title
    assert_equal "Dublin, OH", listings.first.location
    assert_equal "125,000", listings.first.mileage
    assert_equal "https://www.autotrader.com/cars-for-sale/vehicle/222", listings.first.link
  end

  test "returns empty results when request fails" do
    service = AutotraderCarSearch.new(
      query: "",
      max_price: 9000,
      zip: "43085",
      html_fetcher: ->(_url) { raise StandardError, "execution expired" }
    )

    assert_equal [], service.call
  end

  private

  def sample_html
    <<~HTML
      <html>
        <body>
          <script data-cmp="lstgSchema" type="application/ld+json">
            {
              "name": "Used 2015 Honda Civic EX",
              "offers": {
                "price": "9200",
                "url": "https://www.autotrader.com/cars-for-sale/vehicle/111",
                "seller": {
                  "address": {
                    "addressLocality": "Columbus",
                    "addressRegion": "OH"
                  }
                }
              },
              "mileageFromOdometer": {
                "value": "98,765"
              },
              "image": "https://images.example.com/111.jpg"
            }
          </script>

          <script data-cmp="lstgSchema" type="application/ld+json">
            {
              "name": "Used 2011 Toyota Corolla LE",
              "offers": {
                "price": "12000",
                "url": "https://www.autotrader.com/cars-for-sale/vehicle/333",
                "seller": {
                  "address": {
                    "addressLocality": "Columbus",
                    "addressRegion": "OH"
                  }
                }
              },
              "mileageFromOdometer": {
                "value": "110,000"
              },
              "image": "https://images.example.com/333.jpg"
            }
          </script>

          <script data-cmp="lstgSchema" type="application/ld+json">not-json</script>

          <script data-cmp="lstgSchema" type="application/ld+json">
            {
              "name": "Used 2012 Honda Civic LX",
              "offers": {
                "price": "8700",
                "url": "/cars-for-sale/vehicle/222",
                "seller": {
                  "address": {
                    "addressLocality": "Dublin",
                    "addressRegion": "OH"
                  }
                }
              },
              "mileageFromOdometer": {
                "value": "125,000"
              },
              "image": "https://images.example.com/222.jpg"
            }
          </script>
        </body>
      </html>
    HTML
  end
end
