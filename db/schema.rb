# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_03_020000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  # Custom types defined in this database.
  # Note that some types may not work with other database engines. Be careful if changing database.
  create_enum "weight_unit", ["lb", "kg"]

  create_table "account_jwt_refresh_keys", force: :cascade do |t|
    t.datetime "deadline", null: false
    t.string "key", null: false
    t.bigint "pilot_id", null: false
    t.index ["key"], name: "index_account_jwt_refresh_keys_on_key", unique: true
    t.index ["pilot_id"], name: "index_account_jwt_refresh_keys_on_pilot_id"
  end

  create_table "account_login_change_keys", force: :cascade do |t|
    t.string "key", null: false
    t.string "login", null: false
    t.datetime "deadline", null: false
  end

  create_table "account_password_reset_keys", force: :cascade do |t|
    t.datetime "deadline", null: false
    t.datetime "email_last_sent", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "key", null: false
  end

  create_table "account_verification_keys", force: :cascade do |t|
    t.datetime "email_last_sent", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "key", null: false
    t.datetime "requested_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
  end

  create_table "account_webauthn_keys", primary_key: ["account_id", "webauthn_id"], force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "label"
    t.datetime "last_use", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "public_key", null: false
    t.integer "sign_count", default: 0, null: false
    t.string "webauthn_id", null: false
  end

  create_table "account_webauthn_user_ids", force: :cascade do |t|
    t.string "webauthn_id", null: false
  end

  create_table "flights", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date", null: false
    t.string "description"
    t.bigint "pilot_id", null: false
    t.datetime "updated_at", null: false
    t.string "uuid", null: false
    t.index ["pilot_id"], name: "index_flights_on_pilot_id"
    t.index ["uuid"], name: "index_flights_on_uuid", unique: true
  end

  create_table "loads", force: :cascade do |t|
    t.decimal "bags_weight", precision: 8, scale: 2, default: "0.0", null: false
    t.boolean "covid19_vaccination", default: false, null: false
    t.datetime "created_at", null: false
    t.bigint "flight_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.decimal "weight", precision: 8, scale: 2, default: "0.0", null: false
    t.index ["flight_id", "slug"], name: "index_loads_on_flight_id_and_slug", unique: true
    t.index ["flight_id"], name: "index_loads_on_flight_id"
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.string "client_id", null: false
    t.string "client_secret"
    t.string "name", null: false
    t.text "redirect_uri", null: false
    t.string "scopes", null: false
    t.string "token_endpoint_auth_method", null: false
    t.string "grant_types", null: false
    t.string "response_types", null: false
    t.string "registration_access_token"
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["client_id"], name: "index_oauth_applications_on_client_id", unique: true
  end

  create_table "oauth_grants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "oauth_application_id", null: false
    t.string "type", null: false
    t.text "redirect_uri", null: false
    t.string "code"
    t.string "scopes", null: false
    t.datetime "expires_in", null: false
    t.datetime "revoked_at"
    t.string "token"
    t.string "refresh_token"
    t.string "code_challenge"
    t.string "code_challenge_method"
    t.string "resource", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id"], name: "index_oauth_grants_on_account_id"
    t.index ["code"], name: "index_oauth_grants_on_code", unique: true
    t.index ["oauth_application_id"], name: "index_oauth_grants_on_oauth_application_id"
    t.index ["refresh_token"], name: "index_oauth_grants_on_refresh_token", unique: true
    t.index ["token"], name: "index_oauth_grants_on_token", unique: true
  end

  create_table "oauth_refresh_token_uses", force: :cascade do |t|
    t.bigint "oauth_grant_id", null: false
    t.string "token_hash", null: false
    t.index ["oauth_grant_id"], name: "index_oauth_refresh_token_uses_on_oauth_grant_id"
    t.index ["token_hash"], name: "index_oauth_refresh_token_uses_on_token_hash", unique: true
  end

  create_table "pilots", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "locale"
    t.string "name", null: false
    t.string "password_hash"
    t.integer "status_id", default: 1, null: false
    t.datetime "updated_at", null: false
    t.enum "weight_unit", default: "lb", null: false, enum_type: "weight_unit"
    t.index "lower((email)::text)", name: "index_pilots_on_lower_email", unique: true
    t.index ["email"], name: "index_pilots_on_email", unique: true
  end

  add_foreign_key "account_jwt_refresh_keys", "pilots", on_delete: :cascade
  add_foreign_key "account_login_change_keys", "pilots", column: "id", on_delete: :cascade
  add_foreign_key "account_password_reset_keys", "pilots", column: "id", on_delete: :cascade
  add_foreign_key "account_verification_keys", "pilots", column: "id", on_delete: :cascade
  add_foreign_key "account_webauthn_keys", "pilots", column: "account_id", on_delete: :cascade
  add_foreign_key "account_webauthn_user_ids", "pilots", column: "id", on_delete: :cascade
  add_foreign_key "flights", "pilots", on_delete: :cascade
  add_foreign_key "loads", "flights", on_delete: :cascade
  add_foreign_key "oauth_grants", "oauth_applications", on_delete: :cascade
  add_foreign_key "oauth_grants", "pilots", column: "account_id", on_delete: :cascade
  add_foreign_key "oauth_refresh_token_uses", "oauth_grants", on_delete: :cascade
end
