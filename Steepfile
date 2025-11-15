# Steepfile - Steep型チェッカーの設定ファイル

D = Steep::Diagnostic

target :app do
  # 型チェック対象のディレクトリ
  signature "sig"

  # 型チェックするRubyファイル
  check "app"

  # 型チェック対象から除外するファイル
  ignore "app/mailers/**/*.rb"
  ignore "app/jobs/**/*.rb"

  # RBS標準ライブラリの型定義を使用
  # library "pathname"
  # library "logger"
  # library "mutex_m"

  # gem_rbs_collectionで管理されている型定義を使用
  configure_code_diagnostics(D::Ruby.strict)
end

# テストコードの型チェック（オプション）
# target :spec do
#   signature "sig"
#   check "spec"
#   configure_code_diagnostics(D::Ruby.lenient)
# end
