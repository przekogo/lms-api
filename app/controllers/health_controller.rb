class HealthController < ApplicationController
  def up
    head :ok
  end

  def ready
    ActiveRecord::Base.with_connection { |connection| connection.select_value("SELECT 1") }
    head :ok
  rescue ActiveRecord::ActiveRecordError, PG::Error
    head :service_unavailable
  end
end
