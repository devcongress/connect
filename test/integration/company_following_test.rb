require "test_helper"

class CompanyFollowingTest < ActionDispatch::IntegrationTest
  include Plutonium::Testing::AuthHelpers
  include AccountsTestHelper

  setup do
    @profile = create_profile!(name: "Ada Lovelace", handle: "ada", visibility: :everyone)
    @company = create_company!(name: "Acme Labs").tap do |company|
      company.update!(tagline: "Infrastructure for growing teams", city: "Accra", country: "Ghana")
    end
  end

  test "a developer follows and unfollows a company" do
    login_user(@profile.user)

    post "/companies/acme-labs/follow"

    assert_redirected_to "/companies/acme-labs"
    assert @profile.reload.following_company?(@company)
    assert_no_difference("Network::CompanyFollow.count") { post "/companies/acme-labs/follow" }
    follow_redirect!
    assert_includes response.body, "You&#39;re following Acme Labs."
    assert_select "form[action='/companies/acme-labs/follow'] button", text: /Following/
    assert_select "form[action='/companies/acme-labs/follow'] button span", text: "Unfollow"
    assert_select "span", text: /1 follower/

    delete "/companies/acme-labs/follow"

    assert_not @profile.reload.following_company?(@company)
  end

  test "following requires a developer profile" do
    post "/companies/acme-labs/follow"
    assert_redirected_to "/users/login"

    login_user(create_user!)
    post "/companies/acme-labs/follow"
    assert_redirected_to "/setup/developer/new"

    assert_equal 0, Network::CompanyFollow.count
  end

  test "a throttled follow explains the limit without creating a record" do
    login_user(@profile.user)
    store = Site::CompanyFollowsController.cache_store
    store.define_singleton_method(:increment) { |*| 31 }

    assert_no_difference("Network::CompanyFollow.count") { post "/companies/acme-labs/follow" }
    assert_redirected_to "/companies/acme-labs"
    assert_match(/following companies too quickly/, flash[:alert])
  ensure
    store&.singleton_class&.remove_method(:increment)
  end

  test "failed company follow validation is visible to the developer" do
    login_user(@profile.user)
    validation = ->(follow) { follow.errors.add(:base, "This follow could not be saved") }
    Network::CompanyFollow.validate(validation)

    assert_no_difference("Network::CompanyFollow.count") { post "/companies/acme-labs/follow" }
    assert_redirected_to "/companies/acme-labs"
    assert_equal "This follow could not be saved", flash[:alert]
  ensure
    Network::CompanyFollow.skip_callback(:validate, :before, validation) if validation
  end

  test "personal posting spaces cannot be followed" do
    personal = Company.personal_for!(@profile.user)
    login_user(@profile.user)

    post "/companies/#{personal.slug}/follow"

    assert_response :not_found
    assert_equal 0, Network::CompanyFollow.count
  end

  test "followed companies appear in the developer network" do
    follow = @profile.company_follows.create!(company: @company)
    assert_equal "Ada Lovelace follows Acme Labs", follow.to_label
    assert_equal " follows ", Network::CompanyFollow.new.to_label
    login_user(@profile.user)

    get "/developer/ada/network", params: {tab: "companies"}

    assert_response :success
    assert_select "a[href='/companies/acme-labs']", "Acme Labs"
    assert_includes response.body, "Infrastructure for growing teams"
    assert_select "form[action='/companies/acme-labs/follow'] button", text: /Following/
  end
end
