# frozen_string_literal: true

# app/infrastructure配下のファイルを手動でロード
# Zeitwerkがapp/infrastructureをトップレベルとして扱うため、
# Infrastructureモジュール配下のクラスとして認識させるには明示的な読み込みが必要
Dir[Rails.root.join("app/infrastructure/**/*.rb")].sort.each { |f| require f }
