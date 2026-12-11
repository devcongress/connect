require "test_helper"

class AccountSecurityTest < ActionDispatch::IntegrationTest
  include AccountsTestHelper
  include ActionMailer::TestHelper
  include Plutonium::Testing::AuthHelpers

  %i[user admin].each do |role|
    test "#{role} reset links change the password once and notify the account holder" do
      account, mailer = if role == :user
        [create_user!, Rodauth::UserMailer]
      else
        [create_admin!, Rodauth::AdminMailer]
      end
      reset_route = "/#{role}s/reset-password"

      mail = capture_emails do
        post "#{reset_route}-request", params: {email: account.email}
      end.sole
      assert_equal [account.email], mail.to
      reset_link = mail.text_part.decoded.lines.find { |line| line.include?("#{reset_route}?") }.strip
      reset_path = URI.parse(reset_link).request_uri

      get reset_path
      follow_redirect! while response.redirect?
      assert_select "form[action=?]", reset_route

      assert_enqueued_email_with mailer, :reset_password_notify, args: [role, account.id] do
        post reset_route, params: {password: "new-password123", "password-confirm": "new-password123"}
      end
      assert BCrypt::Password.new(account.reload.password_hash).is_password?("new-password123")

      get reset_path
      follow_redirect! while response.redirect?
      assert_select "form[action=?]", reset_route, count: 0
    end
  end

  test "changing a password while signed in notifies the user" do
    user = create_user!
    login_user(user)

    assert_enqueued_email_with Rodauth::UserMailer, :change_password_notify, args: [:user, user.id] do
      post "/users/change-password", params: {
        password: "password123", "new-password": "new-password123", "password-confirm": "new-password123"
      }
    end
    assert BCrypt::Password.new(user.reload.password_hash).is_password?("new-password123")
  end

  test "email changes are sent to the new address and applied only after confirmation" do
    user = create_user!
    original_email = user.email
    new_email = "updated@example.com"
    login_user(user)

    mail = capture_emails do
      post "/users/change-login", params: {email: new_email, "login-confirm": new_email, password: "password123"}
    end.sole
    assert_equal [new_email], mail.to
    assert_equal original_email, user.reload.email
    link = mail.text_part.decoded.lines.find { |line| line.include?("/users/verify-login-change?") }.strip

    get URI.parse(link).request_uri
    follow_redirect! while response.redirect?
    assert_select "form[action='/users/verify-login-change']"
    post "/users/verify-login-change"

    assert_equal new_email, user.reload.email
  end

  test "user and admin logins only issue remember cookies when requested" do
    {user: create_user!, admin: create_admin!}.each do |role, account|
      login_path = "/#{role}s/login"
      reset!
      login_as(account, portal: role)
      assert_nil cookies["_#{role}_remember"]

      reset!
      post login_path, params: {email: account.email, password: "password123", remember: "remember"}
      assert cookies["_#{role}_remember"].present?, "Expected a remember cookie for #{role}"
    end
  end

  private

  def create_admin!
    Admin.create!(email: "admin@example.com", status: :verified, password_hash: BCrypt::Password.create("password123"))
  end
end
