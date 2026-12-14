class ApplicationController < ActionController::API
  wrap_parameters false
  before_action :validate_input

  rescue_from StandardError do |exception|
    Rails.error.report(exception, handled: true)
    render_error(:internal_server_error, "Internal server error.")
  end

  rescue_from ActionController::BadRequest, ActionDispatch::Http::Parameters::ParseError,
              ActionController::ParameterMissing do
    render_error(:bad_request, "Malformed or unknown input.")
  end

  rescue_from ActiveRecord::RecordNotFound do
    render_error(:not_found, "Resource not found.")
  end

  rescue_from ActiveRecord::RecordNotUnique do
    render_error(:conflict, "Resource already exists.")
  end

  rescue_from ActiveRecord::RecordInvalid do |exception|
    if exception.record.errors.of_kind?(:serial_number, :taken)
      render_error(:conflict, "Serial number already exists.")
      next
    end

    errors = exception.record.errors.map do |error|
      { code: error.type, message: error.full_message, field: error.attribute }
    end
    render json: { errors: errors }, status: :unprocessable_content
  end

  private

  def validate_input
    raise ActionController::BadRequest unless request.query_parameters.empty? && request.request_parameters.empty?
  end

  def render_error(code, message)
    render json: { errors: [{ code: code, message: message }] }, status: code
  end
end
