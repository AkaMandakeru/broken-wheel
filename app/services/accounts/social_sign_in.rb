# frozen_string_literal: true

module Accounts
  # Signing in with a verified Google or Apple profile (SocialLogin::Profile):
  # the player it's connected to, or a new account.
  #
  # An existing account with the same email is never connected on the email
  # alone. Sign-up doesn't confirm addresses, so someone could register a
  # stranger's email, wait for them to arrive through Google, and still hold
  # the password. The account's password is asked for once instead.
  class SocialSignIn
    # status: :signed_in, :registered, :locked, :link_required,
    # :invalid_password, :email_unverified or :invalid (user carries the errors)
    Result = Data.define(:status, :user)

    def self.call(profile, **) = new(profile, **).call

    # `names` are what the app got from Apple, which shares them only with the
    # device and only the first time. `password` connects an existing account.
    def initialize(profile, source:, names: {}, password: nil)
      @profile = profile
      @source = source
      @names = names
      @password = password
    end

    def call
      attempts ||= 0
      sign_in
    rescue ActiveRecord::RecordNotUnique
      # The same first sign-in sent twice: the other request won, so use its rows.
      (attempts += 1) < 2 ? retry : raise
    end

    private

    attr_reader :profile

    def sign_in
      identity = UserIdentity.find_by(provider: profile.provider, uid: profile.uid)
      return signed_in(identity.user) if identity
      return result(:email_unverified) unless profile.email && profile.email_verified

      user = User.find_for_authentication(email: profile.email)
      user ? connect(user) : register
    end

    def connect(user)
      return result(:locked, user) if user.access_locked?
      return result(:link_required, user) if @password.blank?

      # Devise's own check, so wrong guesses count towards the lock.
      unless user.valid_for_authentication? { user.valid_password?(@password.to_s) }
        return result(user.access_locked? ? :locked : :invalid_password, user)
      end

      # A different Google account with the same address replaces the old one.
      user.user_identities.find_or_initialize_by(provider: profile.provider).update!(uid: profile.uid)
      signed_in(user)
    end

    # The password is random: "forgot password" sets a real one for the web.
    def register
      user = User.new(email: profile.email, password: Devise.friendly_token(40), **full_name)
      User.transaction do
        user.save && user.user_identities.create!(provider: profile.provider, uid: profile.uid)
      end
      return result(:invalid, user) unless user.persisted?

      Registration.announce(user, source: @source)
      result(:registered, user)
    end

    # Both names are required, but a Google account may have only one and Apple
    # may send none. The player can change them in their profile.
    def full_name
      {
        first_name: profile.first_name || clean(@names[:first_name]) || I18n.t("api.social.default_first_name"),
        last_name: profile.last_name || clean(@names[:last_name]) || rand(1000..9999).to_s
      }
    end

    def clean(name) = name.to_s.strip.first(100).presence

    def signed_in(user)
      return result(:locked, user) unless user.active_for_authentication?

      # Devise does this from a Warden hook, which the API never runs.
      user.reset_failed_attempts!
      result(:signed_in, user)
    end

    def result(status, user = nil) = Result.new(status: status, user: user)
  end
end
