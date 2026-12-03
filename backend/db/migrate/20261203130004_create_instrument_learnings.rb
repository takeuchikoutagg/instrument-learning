class CreateInstrumentLearnings < ActiveRecord::Migration[8.1]
  def change
    # 行がある＝習得済み、行がない＝未習得（設計4-3）
    create_table :instrument_learnings do |t|
      t.references :user, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :instrument, null: false, foreign_key: { on_delete: :cascade }

      t.timestamps
    end
    add_index :instrument_learnings, %i[user_id instrument_id], unique: true
  end
end
