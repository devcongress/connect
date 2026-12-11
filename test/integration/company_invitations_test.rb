require "test_helper"

class CompanyInvitationsTest < ActionDispatch::IntegrationTest
  include AccountsTestHelper
  include Plutonium::Testing::AuthHelpers

  setup do
    owner = create_user!
    @company = create_company!(owner:)
    @invite = Invites::CompanyUserInvite.create!(
      company: @company, invited_by: owner, email: "new-teammate@example.com", role: :recruiter
    )
  end

  test "the invitation email links to the public acceptance flow" do
    @invite.update!(invitable: @company)
    mail = Invites::CompanyUserInviteMailer.invitation(@invite)

    assert_equal [@invite.email], mail.to
    assert_includes mail.subject, @company.name
    assert_includes mail.html_part.decoded, company_user_invitation_path(token: @invite.token)

    get company_user_invitation_path(token: @invite.token)
    assert_response :success
    assert_select "a[href=?]", company_user_invitation_signup_path(token: @invite.token)
    assert_select "a[href=?]", "/users/login"
  end

  test "signup accepts the invitation only for the invited address and signs that user in" do
    post company_user_invitation_signup_path(token: @invite.token),
      params: {email: "other@example.com", password: "password123", password_confirmation: "password123"}

    assert_response :redirect
    assert @invite.reload.accepted?
    account = @invite.user
    assert_equal @invite.email, account.email
    assert account.verified?
    assert @company.company_users.find_by!(user: account).recruiter?
    assert_not User.exists?(email: "other@example.com")

    get "/company/#{@company.slug}"
    assert_response :success
  end

  test "acceptance redirects guests to the invitation without consuming it" do
    assert_no_difference("CompanyUser.count") do
      post accept_company_user_invitation_path(token: @invite.token)
    end

    assert_redirected_to company_user_invitation_path(token: @invite.token)
    assert @invite.reload.pending?
  end

  test "a signed-in user with another email cannot accept the invitation" do
    login_as(create_user!, portal: :user)

    assert_no_difference("CompanyUser.count") do
      post accept_company_user_invitation_path(token: @invite.token)
    end

    assert_response :forbidden
    assert @invite.reload.pending?
  end

  test "an existing account can accept its invitation after signing in" do
    account = create_user!(email: @invite.email)
    get company_user_invitation_path(token: @invite.token)
    login_as(account, portal: :user)
    assert_response :success
    assert_select "a[href=?]", company_user_invitation_path(token: @invite.token), text: "View Invitation"

    get company_user_invitation_path(token: @invite.token)
    assert_response :success
    assert_select "form[action=?]", accept_company_user_invitation_path(token: @invite.token)

    post accept_company_user_invitation_path(token: @invite.token)
    assert_response :redirect
    assert @invite.reload.accepted?
    assert_equal account, @invite.user
    assert @company.company_users.find_by!(user: account).recruiter?
  end

  test "skipping the welcome prompt leaves the invitation pending" do
    account = create_user!(email: @invite.email)
    get company_user_invitation_path(token: @invite.token)
    login_as(account, portal: :user)

    assert_no_difference("CompanyUser.count") { delete invites_welcome_skip_path }

    assert_response :redirect
    assert @invite.reload.pending?
    assert_nil @invite.user
  end
end
