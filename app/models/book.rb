class Book < ApplicationRecord
  class Retired < StandardError; end

  belongs_to :author
  validates :title, presence: true

  scope :titled, ->(title) { where("title ILIKE ?", "%#{sanitize_sql_like(title)}%") }
end
