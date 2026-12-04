# frozen_string_literal: true

# A Pilot is the primary user account for FlyWeight. Pilots create {Flight}s and
# share them with passengers (who are unauthenticated).
#
# Associations
# ------------
#
# |                 |                                      |
# |:----------------|:-------------------------------------|
# | `flights`       | The {Flight}s created by this pilot. |
# | `webauthn_keys` | Registered passkey credentials.      |
#
# Properties
# ----------
#
# |               |                                                                                                |
# |:--------------|:-----------------------------------------------------------------------------------------------|
# | `name`        | The pilot's name, used to help passengers identify the flight.                                 |
# | `email`       | The pilot's email, used to uniquely identify the pilot and for forgotten passwords.            |
# | `weight_unit` | The pilot's preferred weight unit (`lb` or `kg`) for display. {Load} weights are stored in lb. |
# | `locale`      | The pilot's preferred UI/email language as a BCP-47 tag (e.g. `de-DE`), or `nil` for default. |

class Pilot < ApplicationRecord
  include Rodauth::Rails.model

  # The locales the app is translated into. Mirrors the frontend's `SUPPORTED_LOCALES`.
  SUPPORTED_LOCALES = %w[en en-GB en-CA en-AU de-DE fr-FR].freeze

  enum :weight_unit, {lb: "lb", kg: "kg"}, default: "lb", validate: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :locale, inclusion: {in: SUPPORTED_LOCALES}, allow_nil: true

  has_many :flights, dependent: :delete_all
  has_many :webauthn_keys, class_name:  "AccountWebauthnKey",
                           foreign_key: :account_id,
                           dependent:   :delete_all,
                           inverse_of:  :pilot

  validates :name,
            presence: true,
            length:   {maximum: 200}
  validates :email,
            presence:   true,
            uniqueness: true,
            format:     {with: /\A[^@\s]+@[^@\s]+\z/}

  # @private
  def to_param = email
end
