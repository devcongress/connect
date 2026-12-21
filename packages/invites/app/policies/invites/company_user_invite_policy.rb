# frozen_string_literal: true

module Invites
  class CompanyUserInvitePolicy < Invites::ResourcePolicy
    def create?
      false # Created via InviteUserInteraction
    end

    def read?
      true
    end

    def cancel?
      record.pending?
    end

    def resend?
      record.pending?
    end

    def permitted_attributes_for_read
      [:company, :email, :role, :state, :invited_by, :expires_at, :accepted_at, :user]
    end

    def permitted_associations
      []
    end
  end
end
