# frozen_string_literal: true

require "rails_helper"

RSpec.describe Domain::ValueObjects::BusinessHours do
  describe ".business_day?" do
    subject { described_class.business_day?(time) }

    where(:case_name, :time, :expected) do
      [
        [ "月曜日（平日境界値）", Time.zone.local(2025, 11, 24, 10, 0), true ],
        [ "金曜日（平日境界値）", Time.zone.local(2025, 11, 28, 10, 0), true ],
        [ "土曜日", Time.zone.local(2025, 11, 29, 11, 0), true ],
        [ "日曜日", Time.zone.local(2025, 11, 30, 10, 0), false ]
      ]
    end

    with_them do
      it { is_expected.to be expected }
    end
  end

  describe ".valid_time?" do
    subject { described_class.valid_time?(time) }

    where(:case_name, :time, :expected) do
      [
        [ "平日開始時刻（10:00）", Time.zone.local(2025, 11, 24, 10, 0), true ],
        [ "平日終了時刻（17:30）", Time.zone.local(2025, 11, 24, 17, 30), true ],
        [ "土曜開始時刻（11:00）", Time.zone.local(2025, 11, 29, 11, 0), true ],
        [ "土曜終了時刻（14:30）", Time.zone.local(2025, 11, 29, 14, 30), true ],
        [ "平日開始前（9:30）", Time.zone.local(2025, 11, 24, 9, 30), false ],
        [ "平日終了後（18:00）", Time.zone.local(2025, 11, 24, 18, 0), false ],
        [ "土曜開始前（10:30）", Time.zone.local(2025, 11, 29, 10, 30), false ],
        [ "土曜終了後（15:00）", Time.zone.local(2025, 11, 29, 15, 0), false ],
        [ "15分（10:15）", Time.zone.local(2025, 11, 24, 10, 15), false ],
        [ "秒が0でない（10:00:30）", Time.zone.local(2025, 11, 24, 10, 0, 30), false ],
        [ "日曜日", Time.zone.local(2025, 11, 30, 10, 0), false ]
      ]
    end

    with_them do
      it { is_expected.to be expected }
    end
  end

  describe ".build_invalid_time_message" do
    subject { described_class.build_invalid_time_message(time) }

    context "when 平日の営業時間外" do
      let(:time) { Time.zone.local(2025, 11, 24, 9, 0) }

      it "平日の営業時間を含むメッセージを返す" do
        expect(subject).to include("平日は10:00〜17:30")
        expect(subject).to include("30分刻み")
      end
    end

    context "when 土曜日の営業時間外" do
      let(:time) { Time.zone.local(2025, 11, 29, 10, 0) }

      it "土曜日の営業時間を含むメッセージを返す" do
        expect(subject).to include("土曜日は11:00〜14:30")
        expect(subject).to include("30分刻み")
      end
    end

    context "when 日曜日" do
      let(:time) { Time.zone.local(2025, 11, 30, 10, 0) }

      it "日曜日は休業日であることを示すメッセージを返す" do
        expect(subject).to include("日曜日は休業日")
      end
    end
  end

  describe ".future?" do
    subject { described_class.future?(time) }

    where(:case_name, :time, :expected) do
      [
        [ "未来の日時", 1.day.from_now, true ],
        [ "現在の日時", Time.current, false ],
        [ "過去の日時", 1.day.ago, false ]
      ]
    end

    with_them do
      it { is_expected.to be expected }
    end
  end

  describe ".build_past_time_message" do
    subject { described_class.build_past_time_message }

    it "should be return error message" do
      expect(subject).to eq("開始時刻は未来の日時を指定してください")
    end
  end
end
