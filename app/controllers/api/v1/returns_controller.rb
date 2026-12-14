module Api
  module V1
    class ReturnsController < BaseController
      def update
        loan = Circulation::ReturnCopy.call(loan: Loan.find(params.expect(:id)))
        render json: { data: { id: loan.id, returned_at: loan.returned_at.utc } }
      end

      private

      def validate_input
        raise ActionController::BadRequest unless request.raw_post.empty?

        super
      end
    end
  end
end
