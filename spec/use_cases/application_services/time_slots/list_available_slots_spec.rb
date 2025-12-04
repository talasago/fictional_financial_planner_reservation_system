require "rails_helper"

RSpec.describe UseCases::ApplicationServices::TimeSlots::ListAvailableSlots, type: :use_case do
  describe ".call" do
    subject { described_class.call(fp_id: fp_id) }

    context "when financial planner exists" do
      let(:fp) { create(:user, :financial_planner) }
      let(:fp_id) { fp.id }
      let!(:available_slot1) { create(:time_slot, user: fp, reserved: false, start_time: next_valid_weekday(weeks_ahead: 2, hour: 10, min: 0)) }
      let!(:available_slot2) { create(:time_slot, user: fp, reserved: false, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }
      let(:reserved_time_slot) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 14, min: 0)) }
      let!(:reserved_slot) { Reservation.create_with_time_slot!(create(:user), reserved_time_slot) }

      it "should return only available slots" do
        expect(subject).to include(available_slot1, available_slot2)
        expect(subject).not_to include(reserved_time_slot)
      end

      it "should return slots ordered by start_time" do
        expect(subject.first).to eq(available_slot2)
        expect(subject.second).to eq(available_slot1)
      end

      context "when other FP's slots exist" do
        let(:other_fp) { create(:user, :financial_planner) }
        let!(:other_fp_slot) { create(:time_slot, user: other_fp, reserved: false) }

        it "should return only specified FP's slots" do
          expect(subject).to include(available_slot1, available_slot2)
          expect(subject).not_to include(other_fp_slot)
        end
      end
    end

    context "when financial planner does not exist" do
      let(:fp_id) { 99999 }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(described_class::NotFoundError, "指定されたファイナンシャルプランナーが見つかりません")
      end
    end

    context "when user is not a financial planner" do
      let(:regular_user) { create(:user) }
      let(:fp_id) { regular_user.id }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(described_class::NotFoundError, "指定されたファイナンシャルプランナーが見つかりません")
      end
    end
  end
end
