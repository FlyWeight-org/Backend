# frozen_string_literal: true

source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby "~> 4.0.0"

# CORE
gem "bootsnap", require: false
gem "puma"
gem "rails"
gem "responders"

# FRAMEWORK
gem "bcrypt"
gem "jwt"
gem "mcp"
gem "rack-attack"
gem "rack-cors"
gem "rodauth", ">= 2.51.0", "!= 2.52.0"
gem "rodauth-oauth"
gem "rodauth-rails"
gem "sequel-activerecord_connection"
gem "tilt"
gem "webauthn"

# MODELS
gem "pg"

# VIEWS
gem "alba"
gem "oj"

# MAIL
gem "resend"

# ERRORS
gem "sentry-rails"
gem "sentry-ruby"
gem "vernier"

# METRICS (production only - excluded from test/CI)
gem "webrick", group: %i[development production]
gem "yabeda", group: %i[development production]
gem "yabeda-prometheus", group: %i[development production]
gem "yabeda-puma-plugin", group: %i[development production]
gem "yabeda-rails", group: %i[development production]

group :development do
  # MAIL
  gem "letter_opener"

  # LINT
  gem "brakeman", require: false

  # ERRORS
  gem "binding_of_caller"

  # FLY.IO
  gem "dockerfile-rails"
end

group :doc do
  gem "redcarpet", require: false
  gem "yard", require: false
end

group :test do
  # SPECS
  gem "rails-controller-testing"
  gem "rspec-rails"

  # FACTORIES
  gem "factory_bot_rails"
  gem "faker"

  # ISOLATION
  gem "database_cleaner-active_record"
  gem "webmock"
end
