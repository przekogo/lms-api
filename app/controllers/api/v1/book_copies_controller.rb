module Api
  module V1
    class BookCopiesController < BaseController
      def index
        copies = BookCopy.active.order(:id).preload(:open_loan, book: :author)
        copies = copies.where(book_id: params[:book_id]) if params[:book_id]
        render_page(filter_status(copies)) { |copy| serialize(copy) }
      end

      def show
        copy = BookCopy.find_by!(serial_number: params.expect(:serial_number))
        loans = Loan.where(book_copy: copy).order(borrowed_at: :desc, id: :desc).preload(:reader)
        render json: { data: serialize(copy).merge(loans: loans.map { |loan| serialize_loan(loan) }) }
      end

      def create
        copy = Catalog::AddCopy.call(book: Book.find(params.expect(:id)), serial_number: params[:serial_number])
        render json: { data: serialize(copy) }, status: :created
      end

      def destroy
        Catalog::RetireCopy.call(copy: BookCopy.find_by!(serial_number: params.expect(:serial_number)))
        head :no_content
      end

      private

      def filter_status(copies)
        case params[:status]
        when "available" then copies.where.missing(:open_loan)
        when "borrowed" then copies.joins(:open_loan)
        when "retired" then copies.none
        else copies
        end
      end

      def serialize(copy)
        { serial_number: copy.serial_number, book_id: copy.book_id, title: copy.book.title,
          author: copy.book.author.slice(:id, :name), status: copy.status }
      end

      def serialize_loan(loan)
        { id: loan.id, borrowed_at: loan.borrowed_at.utc, due_on: loan.due_on, returned_at: loan.returned_at&.utc,
          reader: loan.reader.slice(:card_number, :full_name, :email) }
      end

      def validate_input
        case action_name
        when "create"
          raise ActionController::BadRequest unless request.query_parameters.empty?

          validate_copy(request.request_parameters)
        when "index"
          raise ActionController::BadRequest unless request.request_parameters.empty?

          validate_copy_filters(request.query_parameters)
        else super
        end
      end

      def validate_copy_filters(query)
        validate_filters(query, "status", "book_id")
        return if performed? || query["status"].nil? || query["status"].in?(%w[available borrowed retired])

        render json: { errors: [{ code: "invalid", message: "Invalid status.", field: "status" }] },
               status: :unprocessable_content
      end
    end
  end
end
