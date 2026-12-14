class Author < ApplicationRecord
  validates :name, presence: true

  scope :named, ->(name) { where("name ILIKE ?", "%#{sanitize_sql_like(name)}%") }
end
