FROM ruby:3.4

# Install dependencies
RUN apt-get update -qq && apt-get install -y \
    build-essential \
    default-mysql-client \
    && rm -rf /var/lib/apt/lists/*

# Create vscode user
RUN useradd -ms /bin/bash vscode && \
    mkdir -p /workspace && \
    chown -R vscode:vscode /workspace

# Install Rails 8
RUN gem install rails -v '~> 8.0'

WORKDIR /workspace

USER vscode
