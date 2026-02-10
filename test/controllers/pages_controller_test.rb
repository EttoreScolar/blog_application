require "test_helper"
require "minitest/mock"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "should get home" do
    get root_url
    assert_response :success
    assert_select "h1", /Busca de leiloes de terrenos/
  end

  test "should get about" do
    get about_url
    assert_response :success
  end

  test "should show search results" do
    fake_listing = LandAuctionSearch::Listing.new(
      title: "Parcel 9 PIN#24-006-2502",
      source: "PublicSurplus",
      price: 1055,
      location: "MN",
      time_left: "22 hours 37 mins",
      link: "https://www.publicsurplus.com/sms/auction/view?auc=3884819",
      image_url: "https://images.example.com/parcel.jpg"
    )

    fake_service = Struct.new(:call).new([fake_listing])

    LandAuctionSearch.stub :new, ->(**_args) { fake_service } do
      get root_url, params: { search: "1", query: "parcel", max_price: "2000", zip: "" }
    end

    assert_response :success
    assert_select "h2", /Leiloes encontrados: 1/
    assert_select "h3", /Parcel 9/
    assert_select ".badge", /PublicSurplus/
  end
end
