class ReminderPolicy
  OFFSETS = { "due_today" => 0, "upcoming_due" => 3 }.freeze

  def self.dates
    today = Date.current
    OFFSETS.values.map { |days| today + days }
  end

  def self.kind(loan)
    OFFSETS.key((loan.due_on - Date.current).to_i) unless loan.returned_at
  end
end
