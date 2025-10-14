# syntax=docker/dockerfile:1
# check=error=true

# This Dockerfile supports both development (via Dev Containers) and production (via Kamal).
#
# For development:
#   docker-compose -f .devcontainer/docker-compose.yml up
#
# For production:
#   docker build -t workspace .
#   docker run -d -p 80:80 -e RAILS_MASTER_KEY=<value from config/master.key> --name workspace workspace

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version
ARG RUBY_VERSION=3.4.6

# ============================================================================
# Common Base (Shared runtime dependencies for both dev and prod)
# ============================================================================

FROM docker.io/library/ruby:$RUBY_VERSION-slim AS common-base

# Install common runtime packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
    curl \
    default-mysql-client \
    libjemalloc2 \
    libvips \
    && rm -rf /var/lib/apt/lists /var/cache/apt/archives

# ============================================================================
# Build Base (Shared build environment for both dev and prod)
# ============================================================================

FROM common-base AS build-base

# Install build tools and development packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
    build-essential \
    default-libmysqlclient-dev \
    git \
    libyaml-dev \
    pkg-config \
    && rm -rf /var/lib/apt/lists /var/cache/apt/archives

# ============================================================================
# Development Environment (Dev Containers)
# ============================================================================

FROM build-base AS development

# Create vscode user for development
RUN useradd -ms /bin/bash vscode && \
    mkdir -p /workspace && \
    chown -R vscode:vscode /workspace

# Install Rails 8
RUN gem install rails -v '~> 8.0'

# Set bundle path and permissions for vscode user
ENV BUNDLE_PATH="/usr/local/bundle"
RUN mkdir -p $BUNDLE_PATH && \
    chown -R vscode:vscode $BUNDLE_PATH

WORKDIR /workspace

USER vscode

# ============================================================================
# Production Environment (Kamal Deployment)
# ============================================================================

# Base stage for production
FROM common-base AS base

# Rails app lives here
WORKDIR /rails

# Throw-away build stage to reduce size of final image
FROM build-base AS build

# Rails app lives here
WORKDIR /rails

# Set production environment for build
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development"

# Install application gems
COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

# Copy application code
COPY . .

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/

# Final stage for app image
FROM base

# Set production environment
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development"

# Copy built artifacts: gems, application
COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash && \
    chown -R rails:rails db log storage tmp
USER 1000:1000

# Entrypoint prepares the database.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Start server via Thruster by default, this can be overwritten at runtime
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]
