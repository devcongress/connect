require "test_helper"

class CompanyTeamTest < ActionDispatch::IntegrationTest
  include Plutonium::Testing::AuthHelpers
  include AccountsTestHelper
  include ActionMailer::TestHelper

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

  test "a member cannot receive another invitation to the same company" do
    login_user(@owner)
    path = "/company/#{@company.slug}/company/record_actions/invite_user"
    assert_no_difference("Invites::CompanyUserInvite.count") do
      assert_no_enqueued_emails do
        post path, params: {interaction: {email: @recruiter.email.upcase, role: "recruiter"}}
      end
    end
    assert_match(/already.+member/i, response.body)
  end

  test "recruiters cannot edit the company profile" do
    login_user(@recruiter)
    patch "/company/#{@company.slug}/company", params: {company: {name: "Changed"}}

    assert_response :forbidden
    assert_equal "Acme Hiring", @company.reload.name
  end

  test "company and membership policies deny updates when the actor has no membership" do
    outsider = create_user!
    membership = @company.company_users.find_by!(user: @recruiter)
    context = {user: outsider, entity_scope: @company}

    assert_not CompanyPortal::CompanyPolicy.new(@company, **context).update?
    policy = CompanyPortal::CompanyUserPolicy.new(membership, **context)
    assert_not policy.update?
    assert_not policy.destroy?
  end

  test "a company without a founding year still has a details page" do
    login_user(@owner)
    get "/company/#{@company.slug}/company"

    assert_response :success
    assert_includes response.body, @company.name
  end

  test "owners can send, find, resend and cancel a team invitation" do
    login_user(@owner)
    invite_url = "/company/#{@company.slug}/company/record_actions/invite_user"
    email = "new.recruiter@example.com"

    assert_enqueued_emails 1 do
      post invite_url, params: {interaction: {email: email, role: "recruiter"}}
    end
    invite = Invites::CompanyUserInvite.find_by!(company: @company, email: email)
    assert_equal @owner, invite.invited_by
    assert invite.recruiter?
    assert invite.pending?

    Invites::CompanyUserInvite.create!(company: @company, invited_by: @owner, email: "other@example.com", role: :recruiter)
    base = "/company/#{@company.slug}/invites/company_user_invites"
    get base, params: {q: {search: "NEW.RECRUITER"}}
    assert_response :success
    assert_includes response.body, email
    assert_not_includes response.body, "other@example.com"

    get "#{base}/#{invite.id}"
    assert_response :success
    assert_includes response.body, email

    path = "#{base}/#{invite.id}/record_actions"
    assert_enqueued_emails(1) { post "#{path}/resend" }
    assert invite.reload.pending?
    post "#{path}/cancel"
    assert invite.reload.cancelled?

    assert_no_enqueued_emails { post "#{path}/resend" }
    assert_response :forbidden
  end

  test "owners cannot cancel or resend another company's invitations" do
    other_owner = create_user!
    other_company = create_company!(owner: other_owner)
    invite = Invites::CompanyUserInvite.create!(company: other_company, invited_by: other_owner,
      email: "other-team@example.com", role: :recruiter)
    login_user(@owner)

    path = "/company/#{@company.slug}/invites/company_user_invites/#{invite.id}/record_actions"
    assert_no_enqueued_emails { post "#{path}/resend" }
    assert_response :not_found
    post "#{path}/cancel"
    assert_response :not_found
    assert invite.reload.pending?
  end

  test "owners can update and remove other team memberships" do
    login_user(@owner)
    membership = @company.company_users.find_by!(user: @recruiter)
    team_path = "/company/#{@company.slug}/company_users"

    get team_path
    assert_response :success
    assert_includes response.body, @recruiter.email

    get "#{team_path}/#{membership.id}"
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
