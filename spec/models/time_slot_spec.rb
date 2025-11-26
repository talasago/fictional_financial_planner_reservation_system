# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimeSlot, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    # TODO: タスク3.1でreservationsテーブル作成後に有効化
    xit { should have_one(:reservation) }
  end

  # review: カスタムバリデータのテストはほかで実施できているためここでは省略することも検討
  describe "validations" do
    let(:financial_planner) { create(:user, :financial_planner) }
    let(:valid_start_time) { 1.week.from_now.change(hour: 10, min: 0, sec: 0) }

    describe "presence validations" do
      subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: start_time) }

      context "when start_time is nil" do
        let(:start_time) { nil }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("を入力してください")
        end
      end

      context "when start_time is present" do
        let(:start_time) { valid_start_time }

        it { should be_valid }
      end
    end

    describe "#user (FP requirement)" do
      subject(:time_slot) { build(:time_slot, user: user, start_time: valid_start_time) }

      context "when user is a financial_planner" do
        let(:user) { create(:user, :financial_planner) }

        it { should be_valid }
      end

      context "when user is a customer" do
        let(:user) { create(:user, role: :customer) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:user]).to include("は金融プランナーである必要があります")
        end
      end
    end

    describe "#start_time" do
      subject(:time_slot) { build(:time_slot, user: financial_planner, start_time: start_time) }

      context "when start_time is valid (平日 10:00)" do
        let(:start_time) { 1.week.from_now.change(hour: 10, min: 0, sec: 0) }

        it { should be_valid }
      end

      context "when start_time is valid (平日 17:30 - 最後の枠)" do
        let(:start_time) { 1.week.from_now.change(hour: 17, min: 30, sec: 0) }

        it { should be_valid }
      end

      context "when start_time is valid (土曜 11:00)" do
        let(:start_time) do
          saturday = 1.week.from_now.beginning_of_week + 5.days
          saturday.change(hour: 11, min: 0, sec: 0)
        end

        it { should be_valid }
      end

      context "when start_time is valid (土曜 14:30 - 最後の枠)" do
        let(:start_time) do
          saturday = 1.week.from_now.beginning_of_week + 5.days
          saturday.change(hour: 14, min: 30, sec: 0)
        end

        it { should be_valid }
      end

      context "when start_time is on Sunday" do
        let(:start_time) do
          sunday = 1.week.from_now.beginning_of_week + 6.days
          sunday.change(hour: 10, min: 0, sec: 0)
        end

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("日曜日は休業日です")
        end
      end

      context "when start_time is not a 30-minute interval (平日 10:15)" do
        let(:start_time) { 1.week.from_now.change(hour: 10, min: 15, sec: 0) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("平日は10:00〜17:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time is before business hours (平日 9:30)" do
        let(:start_time) { 1.week.from_now.change(hour: 9, min: 30, sec: 0) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("平日は10:00〜17:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time is after business hours (平日 18:00)" do
        let(:start_time) { 1.week.from_now.change(hour: 18, min: 0, sec: 0) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("平日は10:00〜17:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time is before business hours (土曜 10:30)" do
        let(:start_time) do
          saturday = 1.week.from_now.beginning_of_week + 5.days
          saturday.change(hour: 10, min: 30, sec: 0)
        end

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("土曜日は11:00〜14:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time is after business hours (土曜 15:00)" do
        let(:start_time) do
          saturday = 1.week.from_now.beginning_of_week + 5.days
          saturday.change(hour: 15, min: 0, sec: 0)
        end

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("土曜日は11:00〜14:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time has seconds (not zero)" do
        let(:start_time) { 1.week.from_now.change(hour: 10, min: 0, sec: 30) }

        it "is invalid" do
          expect(time_slot).not_to be_valid
          expect(time_slot.errors[:start_time]).to include("平日は10:00〜17:30の30分刻みで予約枠を設定してください")
        end
      end

      context "when start_time is blank" do
        let(:start_time) { nil }

        it "does not add custom validation errors" do
          time_slot.valid?
          expect(time_slot.errors[:start_time]).not_to include("日曜日は休業日です")
        end
      end
    end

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

    describe "#reserved" do
      subject(:time_slot) { build(:time_slot, reserved: reserved) }

      context "when reserved is false (default)" do
        let(:reserved) { false }

        it { should be_valid }
      end

      context "when reserved is true" do
        let(:reserved) { true }

        it { should be_valid }
      end
    end
  end

  describe "factory" do
    it "creates a valid time_slot" do
      time_slot = build(:time_slot)
      expect(time_slot).to be_valid
    end

    it "creates a financial_planner user by default" do
      time_slot = build(:time_slot)
      expect(time_slot.user).to be_financial_planner
    end
  end
end
