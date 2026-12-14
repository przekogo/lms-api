module Api
  module V1
    class AuthorsController < BaseController
      def index
        authors = matching_authors
        meta = pagination(authors.count)
        offset = [(meta[:page] - 1) * meta[:per_page], meta[:total_count]].min
        data = authors.select(:id, :name).offset(offset).limit(meta[:per_page])
        render json: { data: data, meta: meta }
      end

      def create
        author = Author.create!(name: request.request_parameters["name"])
        render json: { data: author.slice(:id, :name) }, status: :created
      end

      private

      def pagination(total_count)
        page = params.fetch(:page, 1).to_i
        per_page = [params.fetch(:per_page, 25).to_i, 100].min
        { page: page, per_page: per_page, total_count: total_count }
      end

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

          validate_filters(query)
        end
      end

      def validate_filters(query)
        raise ActionController::BadRequest unless query.except("name", "page", "per_page").empty?
        raise ActionController::BadRequest unless query.values.all?(String)

        field = query.keys.find do |key|
          key == "name" ? query[key].blank? : !query[key].match?(/\A[1-9]\d*\z/)
        end
        return unless field

        render json: { errors: [{ code: "invalid", message: "Invalid filter.", field: field }] },
               status: :unprocessable_content
      end
    end
  end
end
