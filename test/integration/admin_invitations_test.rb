require "test_helper"

class AdminInvitationsTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper
  include Plutonium::Testing::AuthHelpers

  INVITE_PATH = "/admin/admins/resource_actions/invite"

  test "guests cannot create an admin invitation" do
    assert_no_difference("Admin.count") do
      post INVITE_PATH, params: {interaction: {email: "invitee@example.com", role: "admin"}}
    end

    assert_redirected_to "/admins/login"
  end

  test "the public admin signup route cannot create an account" do
    assert_no_difference("Admin.count") do
      assert_no_enqueued_emails do
        post "/admins/create-account", params: {email: "new-admin@example.com", password: "password123", "password-confirm": "password123"}
      end
    end

    assert_response :not_found
  end

  test "an administrator can invite a regular admin and resend the verification email" do
    login_as(verified_admin, portal: :admin)

    assert_enqueued_emails 1 do
      post INVITE_PATH, params: {interaction: {email: "invitee@example.com", role: "admin"}}
    end

    invitee = Admin.find_by!(email: "invitee@example.com")
    assert invitee.unverified?
    assert invitee.admin?
    assert_nil invitee.password_hash

    travel 1.day do
      post "/admin/admins/#{invitee.id}/record_actions/resend_invite"
    end
    assert_redirected_to "/admin/admins/#{invitee.id}"
    assert_equal "Invitation resent to #{invitee.email}", flash[:notice]
    assert invitee.reload.unverified?
  end

  test "a duplicate invitation does not change a verified admin's role or send email" do
    existing = verified_admin
    login_as(existing, portal: :admin)

    assert_no_difference("Admin.count") do
      assert_no_enqueued_emails do
        post INVITE_PATH, params: {interaction: {email: existing.email, role: "admin"}}
      end
    end

    assert existing.reload.super_admin?
    assert existing.verified?
  end

  test "a verified admin cannot be sent another invitation" do
    admin = verified_admin
    login_as(admin, portal: :admin)

    assert_no_enqueued_emails do
      post "/admin/admins/#{admin.id}/record_actions/resend_invite"
    end

    assert_response :forbidden
  end

  test "the resend interaction rejects a verified admin even if called directly" do
    admin = verified_admin
    interaction = Admin::ResendInviteInteraction.new(view_context: nil, resource: admin)

    assert_no_enqueued_emails { assert interaction.call.failure? }
    assert admin.reload.verified?
  end

  test "resending too soon reports that an invitation was already sent" do
    login_as(verified_admin, portal: :admin)
    post INVITE_PATH, params: {interaction: {email: "new-admin@example.com", role: "admin"}}
    invitee = Admin.find_by!(email: "new-admin@example.com")

    assert_no_enqueued_emails { post "/admin/admins/#{invitee.id}/record_actions/resend_invite" }
    assert invitee.reload.unverified?
    assert_match(/recently|already/i, response.body)
  end

  private

  def verified_admin
    Admin.create!(email: "admin@example.com", status: :verified, password_hash: BCrypt::Password.create("password123"))
  end
end
