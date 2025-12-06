# This file is copied to spec/ when you run 'rails generate rspec:install'
require 'spec_helper'
ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
# Prevent database truncation if the environment is production
abort("The Rails environment is running in production mode!") if Rails.env.production?
# Uncomment the line below in case you have `--require rails_helper` in the `.rspec` file
# that will avoid rails generators crashing because migrations haven't been run yet
# return unless Rails.env.test?
require 'rspec/rails'
# Add additional requires below this line. Rails is not loaded until this point!
require 'rspec/openapi' if ENV['OPENAPI']

# Requires supporting ruby files with custom matchers and macros, etc, in
# spec/support/ and its subdirectories. Files matching `spec/**/*_spec.rb` are
# run as spec files by default. This means that files in spec/support that end
# in _spec.rb will both be required and run as specs, causing the specs to be
# run twice. It is recommended that you do not name files matching this glob to
# end with _spec.rb. You can configure this pattern with the --pattern
# option on the command line or in ~/.rspec, .rspec or `.rspec-local`.
#
# The following line is provided for convenience purposes. It has the downside
# of increasing the boot-up time by auto-requiring all files in the support
# directory. Alternatively, in the individual `*_spec.rb` files, manually
# require only the support files necessary.
#
Rails.root.glob('spec/support/**/*.rb').sort_by(&:to_s).each { |f| require f }

# Note: This project uses Ridgepole for schema management, not Rails migrations.
# Schema is managed via db/Schemafile and applied with `bin/rails db:ridgepole:apply`
RSpec.configure do |config|
  # Use FactoryBot instead of fixtures
  # config.fixture_paths = [
  #   Rails.root.join('spec/fixtures')
  # ]

  # If you're not using ActiveRecord, or you'd prefer not to run each of your
  # examples within a transaction, remove the following line or assign false
  # instead of true.
  config.use_transactional_fixtures = true

  # You can uncomment this line to turn off ActiveRecord support entirely.
  # config.use_active_record = false

  # RSpec Rails uses metadata to mix in different behaviours to your tests,
  # for example enabling you to call `get` and `post` in request specs. e.g.:
  #
  #     RSpec.describe UsersController, type: :request do
  #       # ...
  #     end
  #
  # The different available types are documented in the features, such as in
  # https://rspec.info/features/7-1/rspec-rails
  #
  # You can also this infer these behaviours automatically by location, e.g.
  # /spec/models would pull in the same behaviour as `type: :model` but this
  # behaviour is considered legacy and will be removed in a future version.
  #
  # To enable this behaviour uncomment the line below.
  # config.infer_spec_type_from_file_location!

  # Filter lines from Rails gems in backtraces.
  config.filter_rails_from_backtrace!
  # arbitrary gems may also be filtered via:
  # config.filter_gems_from_backtrace("gem name")
end

# rspec-openapi configuration
# 環境変数OPENAPI=1を設定した場合のみOpenAPI定義を生成
if ENV['OPENAPI']
  RSpec::OpenAPI.path = Rails.root.join("openapi", "openapi.yaml").to_s
  RSpec::OpenAPI.title = "Financial Planner Reservation System API"
  RSpec::OpenAPI.application_version = "1.0.0"
  RSpec::OpenAPI.info = {
    description: "API for managing financial planner reservations"
  }
  RSpec::OpenAPI.servers = [
    { url: "http://localhost:3000", description: "Development server" }
  ]

  # JWT Bearer認証のセキュリティスキーム定義
  RSpec::OpenAPI.security_schemes = {
    'BearerAuth' => {
      type: 'http',
      scheme: 'bearer',
      bearerFormat: 'JWT',
      description: 'JWT token for authentication. Include token in Authorization header as: Bearer {token}'
    }
  }

  # 後処理フック: 401レスポンスを持つエンドポイントに自動的にsecurityを追加
  RSpec::OpenAPI.post_process_hook = lambda do |_path, _records, spec|
    spec[:paths]&.each do |endpoint_path, methods|
      methods.each do |method_name, definition|
        next unless definition.is_a?(Hash) # メソッド以外をスキップ

        # 401レスポンスがある場合、認証が必要と判定
        if definition[:responses]&.key?(:'401')
          definition[:security] = [ { 'BearerAuth' => [] } ]
        end
      end
    end
  end
end
