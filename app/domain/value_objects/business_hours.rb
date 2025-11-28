# frozen_string_literal: true

module Domain
  module ValueObjects
    class BusinessHours
      # 営業時間の定義
      WEEKDAY_START_HOUR = 10
      WEEKDAY_LAST_HOUR = 17
      WEEKDAY_LAST_MINUTE = 30
      SATURDAY_START_HOUR = 11
      SATURDAY_LAST_HOUR = 14
      SATURDAY_LAST_MINUTE = 30
      SLOT_INTERVAL_MINUTES = 30

      def self.business_day?(time)
        time.wday != 0 # 0は日曜日
      end

      # 営業時間・30分刻み検証
      def self.valid_time?(time)
        return false unless business_day?(time)
        return false unless valid_interval?(time)

        if weekday?(time)
          valid_weekday_time?(time)
        elsif saturday?(time)
          valid_saturday_time?(time)
        else
          false
        end
      end

      def self.build_invalid_time_message(time)
        return "日曜日は休業日です" unless business_day?(time)

        if weekday?(time)
          "平日は10:00〜17:30の30分刻みで予約枠を設定してください"
        else
          "土曜日は11:00〜14:30の30分刻みで予約枠を設定してください"
        end
      end

      def self.future?(time)
        time > Time.current
      end

      def self.build_past_time_message
        "開始時刻は未来の日時を指定してください"
      end

      # private相当のクラスメソッド

      def self.weekday?(time)
        (1..5).include?(time.wday) # 1-5は月〜金
      end

      def self.saturday?(time)
        time.wday == 6
      end

      def self.valid_interval?(time)
        time.min.in?([ 0, 30 ]) && time.sec == 0
      end

      def self.valid_weekday_time?(time)
        hour = time.hour
        min = time.min

        return true if hour >= WEEKDAY_START_HOUR && hour < WEEKDAY_LAST_HOUR
        return true if hour == WEEKDAY_LAST_HOUR && min == WEEKDAY_LAST_MINUTE

        false
      end

      def self.valid_saturday_time?(time)
        hour = time.hour
        min = time.min

        return true if hour >= SATURDAY_START_HOUR && hour < SATURDAY_LAST_HOUR
        return true if hour == SATURDAY_LAST_HOUR && min == SATURDAY_LAST_MINUTE

        false
      end

      private_class_method :weekday?, :saturday?, :valid_interval?,
        :valid_weekday_time?, :valid_saturday_time?
    end
  end
end
