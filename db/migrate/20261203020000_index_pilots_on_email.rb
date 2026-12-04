# frozen_string_literal: true

class IndexPilotsOnEmail < ActiveRecord::Migration[8.1]
  def change
    add_index :pilots, :email, unique: true
  end
end
