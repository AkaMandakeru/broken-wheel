class Club < ApplicationRecord
  SPORTS = Challenge::SPORTS

  belongs_to :created_by, class_name: "User"
  has_many :club_memberships
  has_many :members, through: :club_memberships, source: :user

  validates :name, presence: true, length: { maximum: 100 }
  validates :description, length: { maximum: 2000 }
  validates :sport, inclusion: { in: SPORTS }, allow_blank: true, if: :sport_changed?

  # The clubs list.
  scope :biggest_first, -> { includes(:created_by).order(member_count: :desc) }
end
