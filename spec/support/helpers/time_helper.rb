# frozen_string_literal: true

module TimeHelper
  # 次の有効な営業日時を返す
  # デフォルトは平日10:00
  def next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0, sec: 0)
    target_time = weeks_ahead.weeks.from_now.change(hour: hour, min: min, sec: sec)

    # 日曜日(wday == 0)の場合は翌日(月曜日)にシフト
    target_time += 1.day if target_time.wday == 0

    target_time
  end
end

RSpec.configure do |config|
  config.include TimeHelper
end

# FactoryBotでもTimeHelperを利用可能にする
FactoryBot::SyntaxRunner.include(TimeHelper)
