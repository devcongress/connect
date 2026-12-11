# frozen_string_literal: true

module Invites
  class CompanyUserInvitationsController < ApplicationController
    include Plutonium::Auth::Rodauth(:user)
    include Plutonium::Invites::Controller

    prepend_view_path Invites::Engine.root.join("app/views")
    layout "invites/invitation"
    helper_method :login_path

    private

    def invite_class
      ::Invites::CompanyUserInvite
    end

    def invitation_path_for(token)
      company_user_invitation_path(token: token)
    end

    def user_class
      User
    end

    def after_accept_path
      rodauth.login_redirect
    end

    def login_path
      rodauth.login_path
    end

    # Override: this controller is accessed by unauthenticated users,
    # and the default current_user raises when not logged in.
    def current_user
      rodauth.rails_account if rodauth.logged_in?
    end

    def create_user_for_signup(_email, password)
      # A company invitation verifies only the address it was sent to.
      User.create!(
        email: @invite.email.downcase,
        password_hash: rodauth.password_hash(password),
        status: :verified
      )
    end

    def sign_in_user(user)
      rodauth.account_from_login(user.email)
      # login_session just persists the session; `login` would redirect to
      # rodauth.login_redirect and short-circuit our post-accept redirect.
      rodauth.login_session("signup")
    end
  end
end
