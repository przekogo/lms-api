module Api
  module V1
    class BaseController < ApplicationController
      rescue_from Book::Retired do
        render json: { errors: [{ code: "book_retired", message: "Book is retired." }] }, status: :conflict
      end

      rescue_from BookCopy::Borrowed do
        render_error(:conflict, "Copy has an open loan.")
      end

      def not_found
        render_error(:not_found, "Resource not found.")
      end

      private

      def validate_copy(body)
        return if body.is_a?(Hash) && body.keys == ["serial_number"] && body["serial_number"].is_a?(String)

        raise ActionController::BadRequest
      end

      def render_page(records, &serializer)
        meta = pagination(records.count(:all))
        offset = [(meta[:page] - 1) * meta[:per_page], meta[:total_count]].min
        data = records.offset(offset).limit(meta[:per_page])
        data = data.map(&serializer) if serializer
        render json: { data: data, meta: meta }
      end

      def pagination(total_count)
        page = params.fetch(:page, 1).to_i
        per_page = [params.fetch(:per_page, 25).to_i, 100].min
        { page: page, per_page: per_page, total_count: total_count }
      end

      def validate_filters(query, text, *numeric)
        raise ActionController::BadRequest unless query.except(text, *numeric, "page", "per_page").empty?
        raise ActionController::BadRequest unless query.values.all?(String)

        field = query.keys.find do |key|
          key == text ? query[key].blank? : !query[key].match?(/\A[1-9]\d*\z/)
        end
        return unless field

        render json: { errors: [{ code: "invalid", message: "Invalid filter.", field: field }] },
               status: :unprocessable_content
      end
    end
  end
end
