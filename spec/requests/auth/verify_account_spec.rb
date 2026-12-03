# frozen_string_literal: true

require "rails_helper"

RSpec.describe "/verify-account" do
  let(:email) { "verify@example.com" }
  let(:password) { "hunter22!" }

  def signup
    post "/signup",
         params: {login: email, name: "Verify Me"},
         as:     :json
  end

  def verification_keys
    ActiveRecord::Base.connection.select_all("SELECT * FROM account_verification_keys")
  end

  def verification_key_count
    verification_keys.count
  end

  def token_from_last_email
    mail = ActionMailer::Base.deliveries.last
    body = mail.text_part&.body&.decoded || mail.html_part&.body&.decoded || mail.body.decoded
    body.match(/key=([^\s"<]+)/)[1]
  end

  describe "POST /signup" do
    it "creates an unverified pilot and a verification key, with no JWT in the response" do
      expect { signup }.to change(Pilot, :count).by(1).
          and change(self, :verification_key_count).by(1)

      expect(response).to have_http_status(:success)
      pilot = Pilot.find_by!(email: email)
      expect(pilot.status_id).to eq(1)

      expect(response.headers["Authorization"]).to be_blank
      expect(response.headers["Refresh-Token"]).to be_blank
      body = response.parsed_body
      expect(body["access_token"]).to be_blank
      expect(body["refresh_token"]).to be_blank

      mail = ActionMailer::Base.deliveries.last
      expect(mail).to be_present
      expect(mail.subject).to eq("Verify your FlyWeight account")
      expect(mail.text_part.body.decoded).to include("/verify-account?key=")
      expect(mail.html_part.body.decoded).to include("/verify-account?key=")
    end
  end

  describe "POST /login (unverified)" do
    it "rejects the login even when the row already holds a password hash" do
      signup
      pilot = Pilot.find_by!(email: email)
      pilot.update!(password:)
      expect(pilot.status_id).to eq(1)

      post "/login",
           params: {login: email, password:},
           as:     :json
      expect(response).to have_http_status(:forbidden)
      body = response.parsed_body
      expect(body["error"]).to be_present
      expect(response.headers["Authorization"]).to be_blank
    end
  end

  describe "POST /verify-account" do
    let(:pilot) { Pilot.find_by!(email: email) }

    before(:each) { signup }

    def verify(**params) = post("/verify-account", params: {key: token_from_last_email, **params}, as: :json)

    it "verifies the account, sets the password, and logs the pilot in" do
      verify(password:)

      expect(response).to have_http_status(:success)
      expect(pilot.reload.status_id).to eq(2)
      expect(verification_keys.count).to eq(0)
      expect(response.headers["Authorization"]).to be_present
      body = response.parsed_body
      expect(body["refresh_token"]).to be_present
      expect(body).to include("name" => "Verify Me", "email" => email)

      post "/login", params: {login: email, password:}, as: :json
      expect(response).to have_http_status(:success)
    end

    it "replaces a password hash set before verification" do
      pilot.update!(password: "attacker-chosen")
      verify(password:)

      expect(response).to have_http_status(:success)
      post "/login", params: {login: email, password: "attacker-chosen"}, as: :json
      expect(response).to have_http_status(:unauthorized)
      post "/login", params: {login: email, password:}, as: :json
      expect(response).to have_http_status(:success)
    end

    it "rejects a password that is too short without verifying" do
      verify(password: "abc")

      expect(response).to have_http_status(:unprocessable_content)
      expect(pilot.reload.status_id).to eq(1)
    end

    it "rejects an invalid key" do
      post "/verify-account", params: {key: "bogus", password:}, as: :json
      expect(response).to have_http_status(:unauthorized)
      expect(pilot.reload.status_id).to eq(1)
    end
  end
end
