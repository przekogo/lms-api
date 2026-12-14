FROM ruby:3.3.14-slim-trixie AS base
WORKDIR /app
ENV BUNDLE_FROZEN=true
RUN apt-get update && apt-get install -y --no-install-recommends postgresql-client-17 \
    && rm -rf /var/lib/apt/lists/* && gem install bundler -v 4.0.17 --no-document
CMD ["bin/rails", "server", "-b", "0.0.0.0"]

FROM base AS build
RUN apt-get update && apt-get install -y --no-install-recommends build-essential libpq-dev
COPY Gemfile Gemfile.lock ./
RUN BUNDLE_WITHOUT=test bundle install

FROM build AS development
RUN apt-get install -y --no-install-recommends git
RUN bundle install
COPY . .

FROM base AS production
ENV RAILS_ENV=production BUNDLE_WITHOUT=test
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY --exclude=db/demo.rb --exclude=db/seeds.rb --exclude=spec --exclude=docs --exclude=README.md . .
RUN useradd --create-home rails && mkdir -p tmp log && chown rails:rails tmp log
USER rails
