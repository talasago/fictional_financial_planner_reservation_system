# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimeSlot, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    # TODO: タスク3.1でreservationsテーブル作成後に有効化
    xit { should have_one(:reservation) }
  end

  describe "validations" do
    subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: valid_start_time) }

    let(:financial_planner) { create(:user, :financial_planner) }
    let(:valid_start_time) { next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0) }

    it { should validate_presence_of(:start_time).with_message("を入力してください") }

    describe "#user (FP requirement)" do
      context "when user is a financial_planner" do
        subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: valid_start_time) }

        it { should be_valid }
      end

      context "when user is a customer" do
        subject(:time_slot) { build(:time_slot, user: customer, start_time: valid_start_time) }

        let(:customer) { create(:user, role: :customer) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:user]).to eq([ "金融プランナーのみが予約枠を作成できます" ])
        end
      end
    end

    describe "#start_time (未来日付バリデーション)" do
      subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: start_time) }

      context "when start_time is in the past" do
        let(:start_time) { past_valid_weekday(weeks_ago: 1, hour: 10, min: 0) }

        it "is invalid with appropriate error message" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to eq([ "開始時刻は未来の日時を指定してください" ])
        end
      end

      context "when start_time is in the future" do
        let(:start_time) { next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0) }

        it { should be_valid }
      end
    end

    describe "#start_time (営業時間バリデーション)" do
      subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: start_time) }

      # 注: 営業時間の詳細なロジックはBusinessHoursでテスト済み。
      # ここではTimeSlotモデルが正しくBusinessHoursのバリデーションを呼び出すことを確認。

      context "when start_time is valid" do
        let(:start_time) { next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0) }

        it { should be_valid }
      end

      context "when start_time is invalid (営業時間外)" do
        let(:start_time) { next_valid_weekday(weeks_ahead: 1, hour: 9, min: 30) }

        it "is invalid with appropriate error message" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to eq([ "平日は10:00〜17:30の30分刻みで予約枠を設定してください" ])
        end
      end
    end

    # 注: validates :uniquenessは競合状態に脆弱なため使用せず、
    # データベースのUNIQUE制約（user_id, start_time）のみで重複を防止する
    describe "uniqueness" do
      subject(:duplicate_time_slot) { build(:time_slot, user: financial_planner, start_time: existing_time_slot.start_time) }

      let!(:existing_time_slot) { create(:time_slot, user: financial_planner, start_time: valid_start_time) }

      context "when the same FP tries to create a duplicate time slot" do
        it "is invalid due to database unique constraint" do
          expect { duplicate_time_slot.save }.to raise_error(ActiveRecord::RecordNotUnique)
        end
      end

      context "when a different FP creates a time slot at the same time" do
        let(:another_fp) { create(:user, :financial_planner) }
        let(:time_slot_for_another_fp) { build(:time_slot, user: another_fp, start_time: existing_time_slot.start_time) }

        it "is valid" do
          expect(time_slot_for_another_fp).to be_valid
          expect { time_slot_for_another_fp.save }.not_to raise_error
        end
      end
    end
  end
end
