require "test_helper"

class CompanyTeamTest < ActionDispatch::IntegrationTest
  include Plutonium::Testing::AuthHelpers
  include AccountsTestHelper

  setup do
    @owner = create_user!
    @company = create_company!(owner: @owner, name: "Acme Hiring")
    @recruiter = create_user!
    @company.company_users.create!(user: @recruiter, role: :recruiter)
  end

  test "the dashboard's Invite button opens the invite form for owners" do
    login_user(@owner)
    invite_url = "/company/#{@company.slug}/company/record_actions/invite_user"

    get "/company/#{@company.slug}"
    assert_response :success
    assert_select "a[href=?]", invite_url

    get invite_url
    assert_response :success
  end

  test "recruiters don't get an Invite button" do
    login_user(@recruiter)

    get "/company/#{@company.slug}"
    assert_response :success
    assert_select "a[href$=?]", "/record_actions/invite_user", count: 0
  end

  test "owners can update and remove other team memberships" do
    login_user(@owner)
    membership = @company.company_users.find_by!(user: @recruiter)
    team_path = "/company/#{@company.slug}/company_users"

    get team_path
    assert_response :success
    assert_includes response.body, @recruiter.email

    patch "#{team_path}/#{membership.id}", params: {company_user: {role: "owner"}}
    assert membership.reload.owner?

    assert_difference("CompanyUser.count", -1) { delete "#{team_path}/#{membership.id}" }
    assert @company.company_users.find_by!(user: @owner).owner?
  end

  test "owners cannot demote or remove their own membership" do
    login_user(@owner)
    membership = @company.company_users.find_by!(user: @owner)
    path = "/company/#{@company.slug}/company_users/#{membership.id}"

    patch path, params: {company_user: {role: "recruiter"}}
    assert_response :forbidden
    assert membership.reload.owner?

    assert_no_difference("CompanyUser.count") { delete path }
    assert_response :forbidden
  end

  test "recruiters cannot create memberships directly or change another member's role" do
    login_user(@recruiter)
    team_path = "/company/#{@company.slug}/company_users"
    owner_membership = @company.company_users.find_by!(user: @owner)

    assert_no_difference("CompanyUser.count") do
      post team_path, params: {company_user: {role: "owner", user_id: create_user!.id}}
    end
    assert_response :forbidden

    patch "#{team_path}/#{owner_membership.id}", params: {company_user: {role: "recruiter"}}
    assert_response :forbidden
    assert owner_membership.reload.owner?
  end
end
