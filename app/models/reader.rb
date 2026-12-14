class Reader < ApplicationRecord
  normalizes :email, with: ->(email) { email.strip.downcase }

  validates :full_name, :email, presence: true
  validates :email, uniqueness: { case_sensitive: false }
  validates :card_number, format: { with: /\A[0-9]{6}\z/ }, uniqueness: true
  validate :card_is_string

  private

  def card_is_string
    errors.add(:card_number, :invalid) unless card_number_before_type_cast.is_a?(String)
  end
end
