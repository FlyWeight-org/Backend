# frozen_string_literal: true

class IndexPilotEmailsCaseInsensitively < ActiveRecord::Migration[8.1]
  def up
    raise_if_emails_collide_when_lowercased

    execute "UPDATE pilots SET email = lower(email) WHERE email <> lower(email)"
    execute "UPDATE account_login_change_keys SET login = lower(login) WHERE login <> lower(login)"
    remove_index :pilots, :email, name: "index_pilots_on_email"
    add_index :pilots, "lower(email)", unique: true, name: "index_pilots_on_lower_email"
  end

  def down
    remove_index :pilots, name: "index_pilots_on_lower_email"
    add_index :pilots, :email, unique: true, name: "index_pilots_on_email"
  end

  private

  def raise_if_emails_collide_when_lowercased
    collisions = select_values(<<~SQL.squish)
      SELECT lower(email) FROM pilots GROUP BY lower(email) HAVING count(*) > 1
    SQL
    return if collisions.empty?

    raise "Pilot emails collide when lowercased; merge or rename these before migrating: #{collisions.join(", ")}"
  end
end
