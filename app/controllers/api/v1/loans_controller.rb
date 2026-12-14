module Api
  module V1
    class LoansController < BaseController
      rescue_from Circulation::BorrowCopy::Unavailable do
        render_error(:conflict, "Copy is already borrowed.")
      end

      def create
        copy = BookCopy.find_by!(serial_number: params.expect(:serial_number))
        reader = Reader.find_by!(card_number: params.expect(:card_number))
        loan = Circulation::BorrowCopy.call(copy: copy, reader: reader)
        data = loan.slice(:id, :due_on, :returned_at).merge(
          serial_number: copy.serial_number, card_number: reader.card_number, borrowed_at: loan.borrowed_at.utc
        )
        render json: { data: data }, status: :created
      end

      private

      def validate_input
        body = request.request_parameters
        raise ActionController::BadRequest unless request.query_parameters.empty? && body.keys == ["card_number"]
        raise ActionController::BadRequest unless body["card_number"].is_a?(String)
        return if body["card_number"].match?(/\A[0-9]{6}\z/)

        render json: { errors: [{ code: "invalid", message: "Invalid card number.", field: "card_number" }] },
               status: :unprocessable_content
      end
    end
  end
end
