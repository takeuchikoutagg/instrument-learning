# 器具と診療科の紐づけ（多対多。1つの器具は複数の診療科に所属できる）
class InstrumentDepartment < ApplicationRecord
  belongs_to :instrument
  belongs_to :department

  validates :department_id, uniqueness: { scope: :instrument_id }
end
