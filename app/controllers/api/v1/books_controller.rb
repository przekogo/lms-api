module Api
  module V1
    class BooksController < BaseController
      def index
        books = Book.order(:id).preload(:author)
        books = books.where(author_id: params[:author_id]) if params[:author_id]
        books = books.titled(params[:title]) if params[:title]
        render_page(books) { |book| serialize(book) }
      end

      def show
        render json: { data: serialize(Book.find(params.expect(:id))) }
      end

      def create
        author = Author.find(params.expect(:author_id))
        book = Book.create!(author: author, title: params[:title])
        render json: { data: serialize(book) }, status: :created
      rescue ActiveRecord::RecordNotUnique
        render json: { errors: [{ code: "book_already_exists", message: "Book already exists." }] }, status: :conflict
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
        raise ActionController::BadRequest unless body.keys.sort == %w[author_id title]
        raise ActionController::BadRequest unless body["title"].is_a?(String) && body["author_id"].is_a?(Integer)
        return if body["author_id"].positive?

        render json: { errors: [{ code: "invalid", message: "Invalid author.", field: "author_id" }] },
               status: :unprocessable_content
      end
    end
  end
end
