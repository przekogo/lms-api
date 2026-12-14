module Api
  module V1
    class BaseController < ApplicationController
      def not_found
        render_error(:not_found, "Resource not found.")
      end
    end
  end
end
