# frozen_string_literal: true

require "rails_helper"

RSpec.describe "/password-resets" do
  let(:pilot) { create :pilot }

  describe "POST /password-resets" do
    it "sends a password-reset email to an address given in any case" do
      post "/password-resets",
           params: {login: pilot.email.upcase},
           as:     :json
      expect(response).to have_http_status(:no_content)
      expect(ActionMailer::Base.deliveries.last).to be_present
    end

    it "returns 204 even if the email does not exist" do
      post "/password-resets",
           params: {login: "nonexistent@example.com"},
           as:     :json
      expect(response).to have_http_status(:no_content)
    end

    it "sends an unverified pilot its verification link instead" do
      post "/signup", params: {login: "unverified@example.com", name: "Unverified"}, as: :json
      ActiveRecord::Base.connection.execute("UPDATE account_verification_keys SET email_last_sent = NOW() - INTERVAL '1 hour'")

      expect { post "/password-resets", params: {login: "unverified@example.com"}, as: :json }.
          to change(ActionMailer::Base.deliveries, :count).by(1)
      expect(response).to have_http_status(:no_content)
      expect(ActionMailer::Base.deliveries.last.text_part.body.decoded).to include("/verify-account?key=")
    end
  end

  describe "POST /reset-password" do
    before(:each) do
      post "/password-resets",
           params: {login: pilot.email},
           as:     :json
      mail   = ActionMailer::Base.deliveries.last
      body   = mail.text_part&.body&.decoded || mail.html_part&.body&.decoded || mail.body.decoded
      @token = body.match(/key=([^\s"<]+)/)[1]
    end

    it "resets the password" do
      post "/reset-password",
           params: {key: @token, password: "newpass1!"},
           as:     :json
      expect(response).to have_http_status(:success)
      expect { pilot.reload }.to change(pilot, :password_hash)
    end

    it "revokes the pilot's refresh tokens even when reset from a logged-in session" do
      password = "oldpass1!"
      pilot.update!(password:)
      post "/login", params: {login: pilot.email, password:}, as: :json
      refresh_token = response.parsed_body["refresh_token"]
      headers       = {"Authorization" => "Bearer #{response.parsed_body["access_token"]}"}

      post "/reset-password", params: {key: @token, password: "newpass1!"}, headers:, as: :json
      post "/jwt-refresh", params: {refresh_token:}, headers:, as: :json
      expect(response).to have_http_status(:bad_request)
    end

    it "rejects an invalid token" do
      post "/reset-password",
           params: {key: "invalid_token", password: "newpass1!"},
           as:     :json
      expect(response).to have_http_status(:unauthorized)
      expect { pilot.reload }.not_to change(pilot, :password_hash)
    end
  end
end
