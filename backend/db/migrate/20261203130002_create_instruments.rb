class CreateInstruments < ActiveRecord::Migration[8.1]
  def change
    create_table :instruments do |t|
      t.string :code, null: false
      t.string :name, null: false
      t.string :image_source_url
      t.string :image_author
      t.string :image_license

      t.timestamps
    end
    add_index :instruments, :code, unique: true
  end
end
