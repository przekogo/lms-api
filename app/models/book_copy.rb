class BookCopy < ApplicationRecord
  class Borrowed < StandardError; end

  belongs_to :book
  scope :active, -> { where(retired_at: nil) }
  scope :available, -> { active.where.missing(:open_loan) }
  has_one :open_loan, -> { where(returned_at: nil) }, class_name: "Loan", inverse_of: :book_copy,
                                                      dependent: :restrict_with_exception
  validates :serial_number, format: { with: /\A[0-9]{6}\z/ }, uniqueness: true
  validate :serial_is_string

  def status
    return "retired" if retired_at

    open_loan ? "borrowed" : "available"
  end

  private

  def serial_is_string
    errors.add(:serial_number, :invalid) unless serial_number_before_type_cast.is_a?(String)
  end
end
