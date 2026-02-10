require "test_helper"
require "minitest/mock"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "should get home" do
    get root_url
    assert_response :success
    assert_select "h1", /Busca de carros baratos/
  end

  test "should get about" do
    get about_url
    assert_response :success
  end

  test "should show search results" do
    fake_listing = AutotraderCarSearch::Listing.new(
      title: "Used 2013 Honda Civic EX",
      price: 9799,
      location: "Columbus, OH",
      mileage: "97,916",
      link: "https://www.autotrader.com/cars-for-sale/vehicle/123",
      image_url: "https://images.example.com/civic.jpg"
    )

    fake_service = Struct.new(:call).new([fake_listing])

    AutotraderCarSearch.stub :new, ->(**_args) { fake_service } do
      get root_url, params: { search: "1", query: "Civic", max_price: "10000", zip: "43085" }
    end

    assert_response :success
    assert_select "h2", /Resultados encontrados: 1/
    assert_select "h3", /Honda Civic/
  end
end
