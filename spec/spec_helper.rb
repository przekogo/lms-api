require "simplecov"

SimpleCov.start do
  enable_coverage :branch
  cover "app/**/*.rb"
  minimum_coverage line: 95, branch: 90
end
