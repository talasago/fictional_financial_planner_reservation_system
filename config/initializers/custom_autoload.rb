# frozen_string_literal: true

# カスタムモジュール配下のファイルを手動でロード
# Zeitwerkがapp配下のディレクトリをトップレベルとして扱うため、
# モジュール配下のクラスとして認識させるには明示的な読み込みが必要
#
# 例: app/infrastructure/jwt_decoder.rb → Infrastructure::JwtDecoder

CUSTOM_AUTOLOAD_PATHS = %w[
  app/infrastructure
  app/use_cases
  app/domain
].freeze

CUSTOM_AUTOLOAD_PATHS.each do |path|
  Dir[Rails.root.join("#{path}/**/*.rb")].sort.each { |f| require f }
end
