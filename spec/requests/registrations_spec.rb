# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Account" do
  let(:current_password) { Faker::Internet.password }
  let(:pilot) { create :pilot, password: current_password }

  describe "POST /signup" do
    it "creates an unverified pilot without returning tokens" do
      post "/signup",
           params: {login: "new@example.com", password: "securepass", name: "New Pilot"},
           as:     :json
      expect(response).to have_http_status(:success)
      pilot = Pilot.find_by!(email: "new@example.com")
      expect(pilot.name).to eq("New Pilot")
      expect(pilot.status_id).to eq(1)
      body = response.parsed_body
      expect(body["access_token"]).to be_blank
      expect(body["refresh_token"]).to be_blank
    end

    it "handles validation errors" do
      post "/signup",
           params: {login: "invalid", password: "securepass", name: "Test"},
           as:     :json
      expect(response).to have_http_status(:unprocessable_content)
      body = response.parsed_body
      expect(body["error"]).to be_present
    end
  end

  describe "GET /account" do
    it "requires an authenticated user" do
      get "/account", as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    context "[authenticated]" do
      before(:each) { sign_in pilot }

      it "responds with pilot information" do
        get "/account", as: :json

        expect(response).to have_http_status(:success)
        body = response.parsed_body
        expect(body["name"]).to eq(pilot.name)
        expect(body["email"]).to eq(pilot.email)
        expect(body["weight_unit"]).to eq("lb")
        expect(body["passkeys"]).to eq([])
      end
    end
  end

  describe "PUT /account" do
    it "requires an authenticated user" do
      put "/account",
          params: {pilot: {name: "Updated"}},
          as:     :json
      expect(response).to have_http_status(:unauthorized)
    end

    context "[authenticated]" do
      before(:each) { sign_in pilot }

      it "updates a pilot" do
        put "/account",
            params: {pilot: {name: "Updated Name", weight_unit: "kg"}},
            as:     :json
        expect(response).to have_http_status(:success)
        body = response.parsed_body
        expect(body["name"]).to eq("Updated Name")
        expect(pilot.reload.weight_unit).to eq("kg")
      end

      it "ignores an email change" do
        expect do
          put "/account",
              params: {pilot: {name: "Updated Name", email: "updated@example.com"}},
              as:     :json
        end.not_to(change { pilot.reload.email })
        expect(response).to have_http_status(:success)
      end

      it "handles validation errors" do
        put "/account",
            params: {pilot: {name: " "}},
            as:     :json
        expect(response).to have_http_status(:unprocessable_content)
        body = response.parsed_body
        expect(body["errors"]["name"]).to be_present
      end
    end
  end

  describe "POST /change-login" do
    let(:password) { "correct horse" }
    let(:pilot) { create :pilot, password: }

    before(:each) { sign_in pilot }

    it "requires an authenticated user" do
      @_auth_headers = nil
      post "/change-login", params: {login: "new@example.com", password:}, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it "changes the email when given the current password" do
      post "/change-login", params: {login: "new@example.com", password:}, as: :json
      expect(response).to have_http_status(:success)
      expect(pilot.reload.email).to eq("new@example.com")
    end

    it "rejects a wrong password as an invalid field" do
      expect do
        post "/change-login", params: {login: "new@example.com", password: "wrong"}, as: :json
      end.not_to(change { pilot.reload.email })
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["field-error"].first).to eq("password")
    end

    it "rejects another pilot's email in any case" do
      other = create :pilot
      expect do
        post "/change-login", params: {login: other.email.upcase, password:}, as: :json
      end.not_to(change { pilot.reload.email })
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "rejects a malformed email" do
      post "/change-login", params: {login: "not-an-email", password:}, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe "DELETE /account" do
    it "requires an authenticated user" do
      delete "/account", as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    context "[authenticated]" do
      before(:each) { sign_in pilot }

      it "deletes a pilot" do
        delete "/account", as: :json
        expect(response).to have_http_status(:no_content)
        expect { pilot.reload }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
