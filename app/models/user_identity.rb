# frozen_string_literal: true

# A Google or Apple account connected to a player (see Accounts::SocialSignIn).
class UserIdentity < ApplicationRecord
  belongs_to :user

  validates :provider, inclusion: { in: ->(_) { SocialLogin::PROVIDERS.keys } }
  validates :uid, presence: true
end
