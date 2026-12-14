module Api
  module V1
    class BooksController < BaseController
      def index
        books = Book.where(retired_at: nil).order(:id).preload(:author)
        books = books.where(author_id: params[:author_id]) if params[:author_id]
        books = books.titled(params[:title]) if params[:title]
        render_page(books) { |book| serialize(book) }
      end

      def show
        render json: { data: serialize(Book.find(params.expect(:id))) }
      end

      def create
        author = Author.find(params.expect(:author_id))
        serial = params.dig(:copy, :serial_number)
        book = Catalog::CreateBook.call(author: author, title: params[:title], serial_number: serial)
        render json: { data: serialize(book) }, status: :created
      rescue Catalog::CreateBook::AlreadyExists
        render json: { errors: [{ code: "book_already_exists", message: "Book already exists." }] }, status: :conflict
      end

      def destroy
        Catalog::RetireBook.call(book: Book.find(params.expect(:id)))
        head :no_content
      end

      private

      def serialize(book)
        book.slice(:id, :title, :available_copies_count).merge(author: book.author.slice(:id, :name))
      end

      def validate_input
        case action_name
        when "create"
          raise ActionController::BadRequest unless request.query_parameters.empty?

          validate_book(request.request_parameters)
        when "index"
          raise ActionController::BadRequest unless request.request_parameters.empty?

          validate_filters(request.query_parameters, "title", "author_id")
        else super
        end
      end

      def validate_book(body)
        validate_copy(body["copy"]) if body.key?("copy")
        raise ActionController::BadRequest unless body.except("copy").keys.sort == %w[author_id title]
        raise ActionController::BadRequest unless body["title"].is_a?(String) && body["author_id"].is_a?(Integer)
        return if body["author_id"].positive?

        render json: { errors: [{ code: "invalid", message: "Invalid author.", field: "author_id" }] },
               status: :unprocessable_content
      end
    end
  end
end
