class BookCopy < ApplicationRecord
  belongs_to :book
  validates :serial_number, format: { with: /\A[0-9]{6}\z/ }, uniqueness: true
  validate :serial_is_string

  def status
    "available"
  end

  private

  def serial_is_string
    errors.add(:serial_number, :invalid) unless serial_number_before_type_cast.is_a?(String)
  end
end
