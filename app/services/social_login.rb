# frozen_string_literal: true

# Checks the ID tokens the app gets from Google and Apple. A token counts only
# if the provider signed it (their published keys), it was issued for one of
# our apps (`aud`) and it hasn't expired.
#
# A provider is on once its client ids are set, comma separated:
#   GOOGLE_CLIENT_IDS  the web client id the app is built with (and the iOS one)
#   APPLE_CLIENT_IDS   the iOS bundle id
class SocialLogin
  Provider = Data.define(:issuers, :keys_url, :client_ids_env, :nonce_required)

  PROVIDERS = {
    "google" => Provider.new(issuers: %w[https://accounts.google.com accounts.google.com],
                             keys_url: "https://www.googleapis.com/oauth2/v3/certs",
                             client_ids_env: "GOOGLE_CLIENT_IDS", nonce_required: false),
    "apple" => Provider.new(issuers: %w[https://appleid.apple.com],
                            keys_url: "https://appleid.apple.com/auth/keys",
                            client_ids_env: "APPLE_CLIENT_IDS", nonce_required: true)
  }.freeze

  KEYS_TTL = 1.hour
  # An unknown key id refetches the keys (providers rotate them), at most this often.
  KEYS_REFRESH_INTERVAL = 1.minute
  TIMEOUT = 5

  # Bad signature, wrong app, expired, wrong nonce.
  class InvalidToken < StandardError; end
  # Not configured here, or its keys can't be fetched.
  class Unavailable < StandardError; end

  Profile = Data.define(:provider, :uid, :email, :email_verified, :first_name, :last_name)

  class << self
    def providers = PROVIDERS.keys.select { |name| client_ids(name).any? }

    def client_ids(name) = ENV[PROVIDERS.fetch(name).client_ids_env].to_s.split(",").map(&:strip).compact_blank

    def verify!(provider, id_token, nonce: nil)
      raise Unavailable, "#{provider} is not configured" unless providers.include?(provider)

      new(provider).verify!(id_token, nonce: nonce)
    end
  end

  def initialize(name)
    @name = name
    @provider = PROVIDERS.fetch(name)
  end

  def verify!(id_token, nonce:)
    claims, = JWT.decode(id_token.to_s, nil, true,
                         algorithms: [ "RS256" ], jwks: method(:keys),
                         iss: @provider.issuers, verify_iss: true,
                         aud: self.class.client_ids(@name), verify_aud: true,
                         required_claims: %w[sub exp])
    check_nonce!(claims, nonce)
    profile(claims)
  rescue JWT::DecodeError => error
    raise InvalidToken, error.message
  end

  private

  # The app gives the provider SHA-256(nonce) and us the nonce itself, so a
  # token captured on its own can't be used.
  def check_nonce!(claims, nonce)
    return if claims["nonce"].blank? && !@provider.nonce_required

    expected = OpenSSL::Digest::SHA256.hexdigest(nonce.to_s)
    return if nonce.present? && ActiveSupport::SecurityUtils.secure_compare(claims["nonce"].to_s, expected)

    raise InvalidToken, "nonce mismatch"
  end

  def profile(claims)
    Profile.new(provider: @name, uid: claims["sub"].to_s, email: claims["email"].to_s.downcase.strip.presence,
                # Apple has sent this as the string "true".
                email_verified: claims["email_verified"].to_s == "true",
                first_name: claims["given_name"].presence, last_name: claims["family_name"].presence)
  end

  # JWT's key loader: called again with kid_not_found when no key matches.
  def keys(options)
    refetch = options[:kid_not_found] && Rails.cache.write("#{cache_key}/refetched", true, unless_exist: true, expires_in: KEYS_REFRESH_INTERVAL)
    Rails.cache.fetch(cache_key, expires_in: KEYS_TTL, force: refetch.present?) { fetch_keys }
  end

  def cache_key = "social_login/keys/#{@name}"

  def fetch_keys
    uri = URI.parse(@provider.keys_url)
    response = Net::HTTP.start(uri.hostname, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
      http.request(Net::HTTP::Get.new(uri))
    end
    raise Unavailable, "#{@name} keys answered #{response.code}" unless response.code.to_i == 200

    JSON.parse(response.body)
  rescue JSON::ParserError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => error
    raise Unavailable, "#{@name} keys: #{error.message}"
  end
end
