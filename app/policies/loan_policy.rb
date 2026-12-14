class LoanPolicy
  def self.due_on(borrowed_at)
    borrowed_at.in_time_zone.to_date + 30
  end
end
