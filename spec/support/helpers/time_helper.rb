# frozen_string_literal: true

module TimeHelper
  # 次の有効な営業日時を返す
  # デフォルトは平日10:00
  def next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0, sec: 0)
    target_time = weeks_ahead.weeks.from_now.change(hour: hour, min: min, sec: sec)

    # 日曜日(wday == 0)の場合は翌日(月曜日)にシフト
    target_time += 1.day if target_time.wday == 0
    # 土曜日(wday == 6)の場合は2日後(月曜日)にシフト
    target_time += 2.days if target_time.wday == 6

    target_time
  end

  # 過去の有効な営業日時を返す（月曜日に固定）
  # デフォルトは1週間前の平日10:00
  def past_valid_weekday(weeks_ago: 1, hour: 10, min: 0, sec: 0)
    past_date = weeks_ago.weeks.ago
    # 月曜日（wday == 1）になるように調整
    past_date -= (past_date.wday - 1).days if past_date.wday != 1
    past_date.change(hour: hour, min: min, sec: sec)
  end
end

RSpec.configure do |config|
  config.include TimeHelper
end

# FactoryBotでもTimeHelperを利用可能にする
FactoryBot::SyntaxRunner.include(TimeHelper)
