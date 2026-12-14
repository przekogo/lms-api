class ApplicationMailer < ActionMailer::Base
  class DemoDelivery
    def initialize(_settings); end

    def deliver!(message)
      Rails.logger.info(message.encoded)
    end
  end

  default from: "library@example.org"
  self.delivery_method = Rails.env.development? ? DemoDelivery : :test
end
