# frozen_string_literal: true

# A request sets I18n.locale for its thread, which specs share. Without this, a
# page fetched in Portuguese leaves the next example running in Portuguese.
RSpec.configure do |config|
  config.after { I18n.locale = I18n.default_locale }
end
