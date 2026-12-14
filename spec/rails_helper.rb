ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
abort unless Rails.env.test?
require "rspec/rails"
