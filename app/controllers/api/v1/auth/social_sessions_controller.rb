# frozen_string_literal: true

module Api
  module V1
    module Auth
      # "Continue with Google / Apple": swaps the provider's ID token for the
      # same session a password login gives, creating the account if needed.
      class SocialSessionsController < BaseController
        allow_unauthenticated_access only: :create

        rate_limit to: 10, within: 3.minutes, only: :create

        rescue_from SocialLogin::InvalidToken do
          render_error :unauthorized, "invalid_social_token"
        end

        rescue_from SocialLogin::Unavailable do |error|
          Rails.logger.warn("Social login unavailable: #{error.message}")
          render_error :service_unavailable, "social_provider_unavailable"
        end

        def create
          profile = SocialLogin.verify!(params[:provider].to_s, params[:id_token], nonce: params[:nonce])
          result = Accounts::SocialSignIn.call(profile, source: signup_source, password: params[:password],
                                                        names: { first_name: params[:first_name], last_name: params[:last_name] })

          case result.status
          when :signed_in, :registered then start_session(result, profile.provider)
          when :link_required then render_error :conflict, "account_link_required", email: profile.email
          when :invalid_password then render_error :unauthorized, "invalid_credentials"
          when :locked then render_error :unauthorized, "account_locked"
          when :email_unverified then render_error :unprocessable_content, "social_email_unverified"
          when :invalid then render_invalid result.user
          end
        end

        private

        def start_session(result, provider)
          tokens = ApiSession.start!(result.user, device_name: params[:device_name], platform: params[:platform],
                                                  app_version: app_version)
          if result.status == :registered
            result.user.remember_locale(I18n.locale)
            track_event "api.user.registered", user_id: result.user.id, provider: provider
          else
            track_event "api.session.created", user_id: result.user.id, platform: tokens.session.platform, provider: provider
          end
          render_resource SessionResource, tokens, status: :created
        end

        def signup_source
          Accounts::Registration.app_source(platform: params[:platform].presence || request.headers["X-Platform"],
                                            app_version: app_version)
        end
      end
    end
  end
end
