# frozen_string_literal: true

require "sequel/core"
require "rodauth/oauth"

class RodauthApp < Rodauth::Rails::App
  configure do
    Mcp::OauthConfiguration.apply(self)

    # ── Database ──────────────────────────────────────────────────────────

    db Sequel.postgres(extensions: :activerecord_connection, keep_reference: false)

    # ── Features ──────────────────────────────────────────────────────────

    enable :login, :logout, :create_account, :close_account,
           :verify_account,
           :reset_password, :change_password, :change_login, :verify_login_change,
           :jwt, :jwt_refresh,
           :webauthn, :webauthn_login, :webauthn_autofill

    # ── Account table ─────────────────────────────────────────────────────

    accounts_table :pilots
    account_password_hash_column :password_hash
    account_status_column :status_id
    account_open_status_value 2
    account_unverified_status_value 1
    account_closed_status_value 3
    login_column :email

    # ── Routes ────────────────────────────────────────────────────────────

    login_route "login"
    logout_route "logout"
    create_account_route "signup"
    verify_account_route "verify-account"
    # Unverified accounts get a fresh link through the password-reset request,
    # which is captcha-gated and never reveals whether an account exists.
    verify_account_resend_route nil
    reset_password_request_route "password-resets"
    reset_password_route "reset-password"
    # jwt_refresh_route uses default "jwt-refresh"
    close_account_route nil
    change_password_route nil
    change_login_route "change-login"
    verify_login_change_route "verify-login-change"
    # WebAuthn routes (built-in):
    #   POST /webauthn-setup   — register a passkey (authenticated)
    #   POST /webauthn-login   — passwordless login with passkey
    #   POST /webauthn-remove  — handled by our passkeys controller
    webauthn_auth_route nil     # 2FA challenge flow, not used
    webauthn_remove_route nil   # handled by PasskeysController

    use_jwt? true

    # ── JWT ───────────────────────────────────────────────────────────────

    jwt_secret Rails.application.credentials.jwt_secret
    jwt_access_token_period 900 # 15 minutes
    jwt_refresh_token_deadline_interval days: 30

    # The refresh route must accept the (already-expired) access token alongside
    # the refresh token; that is the whole point of refreshing. Without this,
    # refreshing is only possible while the access token is still valid.
    allow_refresh_with_expired_jwt_access_token? true

    # Signal an expired access token as 401 rather than Rodauth's default 400,
    # so the client treats it as an auth challenge and refreshes transparently.
    expired_jwt_access_token_status 401

    # Include the logged-in account's email in the JWT payload for the SPA.
    # A token names only the account its session is logged in as.
    jwt_session_hash do
      h = super()
      h[:e] = account[:email] if account && account_id == session_value
      h
    end

    # Rodauth binds each WebAuthn challenge to the session that requested it,
    # so a response issuing a discoverable-credential (autofill) passkey login
    # challenge must carry that session's JWT even though no account is logged
    # in yet; the SPA sends it back only on the request completing the
    # ceremony. Only a challenge issued before any account is loaded
    # qualifies, so that token never belongs to an account.
    issues_webauthn_login_challenge = -> { !account && json_response.key?(webauthn_auth_challenge_hmac_param) }

    # Suppress the empty JWT that Rodauth would otherwise emit when the
    # session contains no account_id (e.g. after an unverified signup or
    # a failed login attempt).
    set_jwt_token do |token|
      super(token) if session[session_key] || instance_exec(&issues_webauthn_login_challenge)
    end

    # rodauth-rails resets only the Rails session, so also clear the JWT's
    # session hash. Otherwise logout reissues a token for the account, and
    # login carries pre-login keys (such as a WebAuthn challenge's HMAC) into
    # the logged-in token.
    clear_session do
      session.clear if use_jwt?
      super()
    end

    # ── JWT refresh keys table ────────────────────────────────────────────

    jwt_refresh_token_table :account_jwt_refresh_keys
    jwt_refresh_token_id_column :id
    jwt_refresh_token_account_id_column :pilot_id
    jwt_refresh_token_key_column :key
    jwt_refresh_token_deadline_column :deadline

    # ── Password ──────────────────────────────────────────────────────────

    password_minimum_length 6
    password_maximum_length 128
    require_password_confirmation? false
    require_login_confirmation? false
    change_login_requires_password? true

    # The SPA treats a 401 as a lapsed session, so a wrong current password on
    # the logged-in change-login route is reported as an invalid field.
    invalid_password_error_status do
      (current_route == :change_login) ? invalid_field_error_status : super()
    end

    # Pilot emails are unique regardless of case, which the database index
    # alone doesn't enforce. The check runs both when a change is requested and
    # when its link is confirmed, since another pilot may sign up in between.
    login_taken_by_another_account = ->(login) do
      account_table_ds.exclude(account_id_column => account_id).
          where(Sequel.function(:lower, login_column) => login.downcase).
          any?
    end

    change_login do |login|
      if instance_exec(login, &login_taken_by_another_account)
        set_login_requirement_error_message(:already_an_account_with_this_login, already_an_account_with_this_login_message)
        false
      else
        super(login)
      end
    end

    verify_login_change do
      if instance_exec(verify_login_change_new_login, &login_taken_by_another_account)
        remove_verify_login_change_key
        false
      else
        super()
      end
    end

    # ── JSON API mode ─────────────────────────────────────────────────────

    only_json? { !request.path.start_with?("/oauth/") }

    # ── Email ─────────────────────────────────────────────────────────────

    email_from "donotreply@flyweight.org"

    send_reset_password_email do
      frontend = Rails.application.config.urls.frontend
      token_key = convert_email_token_key(reset_password_key_value)
      token = "#{account_id}#{token_separator}#{token_key}"
      link = "#{frontend}/reset-password?key=#{token}"
      RodauthMailer.reset_password(account[:email], link, account[:locale]).deliver_now
    end

    send_verify_account_email do
      frontend = Rails.application.config.urls.frontend
      token_key = convert_email_token_key(verify_account_key_value)
      token = "#{account_id}#{token_separator}#{token_key}"
      link = "#{frontend}/verify-account?key=#{token}"
      RodauthMailer.verify_account(account[:email], link, account[:locale]).deliver_now
    end

    # A changed email takes effect only once the link sent to the new address is
    # confirmed, so an account can't be pointed at an address its owner doesn't
    # control.
    send_verify_login_change_email do |login|
      frontend = Rails.application.config.urls.frontend
      token_key = convert_email_token_key(verify_login_change_key_value)
      token = "#{account_id}#{token_separator}#{token_key}"
      link = "#{frontend}/verify-login-change?key=#{token}"
      RodauthMailer.verify_login_change(login, link, account[:locale]).deliver_now
    end

    # The previous address is told once the change takes effect, so an owner
    # whose session was used to move the account elsewhere finds out.
    before_verify_login_change { @previous_login = verify_login_change_old_login }
    after_verify_login_change do
      RodauthMailer.login_changed(@previous_login, account[:email], account[:locale]).deliver_now
    end

    # ── WebAuthn ──────────────────────────────────────────────────────────

    webauthn_origin { Rails.application.config.urls.frontend }
    webauthn_rp_id { URI.parse(Rails.application.config.urls.frontend).host }
    webauthn_rp_name "FlyWeight"

    webauthn_keys_account_id_column :account_id
    webauthn_keys_webauthn_id_column :webauthn_id
    webauthn_keys_public_key_column :public_key
    webauthn_keys_sign_count_column :sign_count
    webauthn_keys_last_use_column :last_use

    # Rodauth reads a submitted WebAuthn credential through raw_param, free of
    # the parameter size cap, but its JSON hooks test for one through
    # param_or_nil, which drops values over the cap. A real authenticator's
    # credential exceeds it, so without this exemption those hooks treat the
    # submission as an options request and replace the session's challenge
    # with a fresh one before the credential is checked against it.
    # See https://github.com/jeremyevans/rodauth/issues/528.
    over_max_bytesize_param_value do |key, value|
      value if [webauthn_setup_param, webauthn_auth_param].include?(key)
    end

    # The SPA signs in only with discoverable passkeys. A passkey login that
    # names a login would reveal whether that account exists and list its
    # passkey credential IDs, so it is refused before Rodauth handles the
    # route (and so before any account lookup or options are built).
    before_rodauth do
      next unless current_route == :webauthn_login && param_or_nil(login_param)

      json_response[json_response_error_key] = webauthn_login_error_flash
      return_json_response
    end

    # ── Turnstile (Cloudflare CAPTCHA) ────────────────────────────────────

    require_turnstile = -> do
      next if Rails.env.test? || Rails.env.cypress?

      token = param_or_nil("turnstile_token")
      unless TurnstileVerifier.verify(token, request.ip).success?
        response.status = 400
        response["Content-Type"] = "application/json"
        response.write({"error" => "captcha verification failed"}.to_json)
        request.halt
      end
    end

    # ── Captcha gates ────────────────────────────────────────────────────
    # Use *_route hooks so the captcha is required before Rodauth's account
    # lookup. Otherwise a bot can submit a nonexistent or already-taken
    # email, get the standard 401/422 back, and never need to solve the
    # widget — turning these endpoints into a free enumeration oracle.

    before_create_account_route do
      instance_exec(&require_turnstile) if request.post?
    end

    before_login_route do
      instance_exec(&require_turnstile) if request.post?
    end

    # ── Account creation ──────────────────────────────────────────────────

    before_create_account do
      account[:name] = param("name")
      weight_unit = param_or_nil("weight_unit")
      account[:weight_unit] = weight_unit if Pilot.weight_units.key?(weight_unit)
      locale = param_or_nil("locale")
      account[:locale] = locale if Pilot::SUPPORTED_LOCALES.include?(locale)
      account[:created_at] = Time.current
      account[:updated_at] = Time.current
    end

    # :verify_account suppresses autologin until the account is verified.
    create_account_autologin? false

    # Rodauth rotates the verification key on every clear_tokens event so that
    # an account still awaiting verification keeps a usable key after a
    # password change. Once verification succeeds no key can ever match again,
    # so drop the row rather than leave a dead one behind.
    clear_tokens do |reason|
      super(reason)
      remove_verify_account_key if reason == :verify_account
    end

    # ── Account closure ───────────────────────────────────────────────────

    delete_account_on_close? true

    # ── Response customization ────────────────────────────────────────────
    # Add pilot profile data to the login response.

    add_pilot_profile = -> do
      pilot = Pilot.find(account_id)
      json_response["name"] = pilot.name
      json_response["email"] = pilot.email
      json_response["passkeys"] = pilot.webauthn_keys.order(:last_use).map do |k|
        {"id" => k.webauthn_id, "label" => k.label, "last_used_at" => k.last_use}
      end
    end

    after_login { instance_exec(&add_pilot_profile) }

    # Verifying an account sets the verifier's chosen password (replacing any
    # hash the unverified row already held) and logs them in, so the response
    # matches a login's.
    after_verify_account { instance_exec(&add_pilot_profile) }

    # Apply an optional label to a newly registered passkey.
    after_webauthn_setup do
      label = param_or_nil("label")
      if label.present?
        AccountWebauthnKey.where(account_id: account_id).
            order(:last_use).
            last&.update(label: label)
      end
    end

    # A reset requested while a session is logged in leaves that session's
    # refresh tokens in place, so drop every token the account holds.
    after_reset_password do
      jwt_refresh_token_account_ds(account_id).delete
    end

    send_reset_password_link = -> do
      next if reset_password_email_recently_sent?

      generate_reset_password_key_value
      transaction do
        create_reset_password_key
        send_reset_password_email
      end
    end

    # Prevent email enumeration on password reset requests.
    # Always return 204 regardless of whether the email exists. An account
    # still awaiting verification is sent its verification link instead, where
    # the inbox owner chooses the password.
    before_reset_password_request_route do
      if request.post?
        instance_exec(&require_turnstile)
        if (login = param_or_nil(login_param)) && account_from_login(login)
          if open_account?
            instance_exec(&send_reset_password_link)
          elsif allow_resending_verify_account_email? && !verify_account_email_recently_sent?
            verify_account_email_resend
          end
        end
        response.status = 204
        response.write("")
        request.halt
      end
    end
  end

  route do |request|
    if request.path.start_with?("/oauth/", "/.well-known/oauth-") && !Mcp::Settings.enabled?
      response.status = 404
      request.halt
    end
    rodauth.load_oauth_server_metadata_route if Mcp::Settings.enabled?
    request.rodauth
  end
end
