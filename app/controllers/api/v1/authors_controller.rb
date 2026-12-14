module Api
  module V1
    class AuthorsController < BaseController
      def index
        render_page(matching_authors.select(:id, :name))
      end

      def create
        author = Author.create!(name: request.request_parameters["name"])
        render json: { data: author.slice(:id, :name) }, status: :created
      end

      private

      def matching_authors
        authors = Author.order(:id)
        params[:name] ? authors.named(params[:name]) : authors
      end

      def validate_input
        query = request.query_parameters
        body = request.request_parameters
        if action_name == "create"
          raise ActionController::BadRequest unless query.empty? && body.keys == ["name"]
          raise ActionController::BadRequest unless body["name"].is_a?(String)
        else
          raise ActionController::BadRequest unless body.empty?

          validate_filters(query, "name")
        end
      end
    end
  end
end
