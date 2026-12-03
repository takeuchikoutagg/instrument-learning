class CreateInstrumentDepartments < ActiveRecord::Migration[8.1]
  def change
    create_table :instrument_departments do |t|
      t.references :instrument, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :department, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :instrument_departments, %i[instrument_id department_id], unique: true
  end
end
