# A Google or Apple account a player signs in with. `uid` is the provider's own
# id (`sub`), which never changes; the email there can.
class CreateUserIdentities < ActiveRecord::Migration[8.1]
  def change
    create_table :user_identities do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :provider, null: false
      t.string :uid, null: false
      t.timestamps

      t.index [ :provider, :uid ], unique: true
      t.index [ :user_id, :provider ], unique: true
    end
  end
end
