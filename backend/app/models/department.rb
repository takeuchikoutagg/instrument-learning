class Department < ApplicationRecord
  has_many :instrument_departments, dependent: :delete_all
  has_many :instruments, through: :instrument_departments

  validates :name, presence: true, uniqueness: true
  validates :position, numericality: { only_integer: true }

  # 表示順（要件4-2）。同じ順番なら登録順
  scope :ordered, -> { order(:position, :id) }
end
