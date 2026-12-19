# frozen_string_literal: true

module Invites
  class CompanyUserInviteMailer < ApplicationMailer
    prepend_view_path Invites::Engine.root.join("app/views")

    def invitation(invite)
      @invite = invite
      @invitation_url = company_user_invitation_url(token: invite.token)

      mail(
        to: invite.email,
        subject: "You're invited to join #{@invite.entity.to_label} on DevCongress Connect"
      )
    end
  end
end
