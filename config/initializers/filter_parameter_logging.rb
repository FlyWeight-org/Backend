# frozen_string_literal: true

# Be sure to restart your server when you modify this file.

# Configure parameters to be partially matched (e.g. passw matches password) and filtered from the log file.
# Use this to limit dissemination of sensitive information.
# See the ActiveSupport::ParameterFilter documentation for supported notations and behaviors.
Rails.application.config.filter_parameters += %i[
    code code_verifier code_challenge state arguments params
    passw name weight vaccination email secret token jwt _key crypt salt certificate otp ssn cvv cvc
]
Rails.application.config.filter_parameters << /\Akey\z/
