class Instrument < ApplicationRecord
  has_many :instrument_departments, dependent: :delete_all
  has_many :departments, through: :instrument_departments
  has_many :instrument_learnings, dependent: :delete_all

  # 器具の写真（フリー素材）。クレジットは image_author など（要件8-2）
  has_one_attached :image

  validates :code, presence: true, uniqueness: true
  validates :name, presence: true
end
