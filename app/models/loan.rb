class Loan < ApplicationRecord
  belongs_to :book_copy
  belongs_to :reader

  validates :borrowed_at, :due_on, presence: true
  validates :returned_at, comparison: { greater_than_or_equal_to: :borrowed_at }, allow_nil: true
end
