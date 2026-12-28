# frozen_string_literal: true

# The company's legal pages for Broken Wheels. The mobile app reads them from
# the config endpoint; the landing page links to them in its footer.
module LegalLinks
  # Link name => [env var that overrides it, page on the company site].
  SOURCES = {
    privacy_policy: [ "PRIVACY_POLICY_URL", "https://mandakeru-labs.com/broken-wheels/privacy" ],
    terms: [ "TERMS_URL", "https://mandakeru-labs.com/broken-wheels/terms" ],
    delete_account: [ "DELETE_ACCOUNT_URL", "https://mandakeru-labs.com/broken-wheels/delete-account" ]
  }.freeze

  def self.all
    SOURCES.transform_values { |(env_var, default)| ENV[env_var].presence || default }
  end
end
