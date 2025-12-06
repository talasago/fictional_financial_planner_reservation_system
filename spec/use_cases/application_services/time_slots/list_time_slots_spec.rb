require "rails_helper"

RSpec.describe UseCases::ApplicationServices::TimeSlots::ListTimeSlots, type: :use_case do
  describe ".call" do
    let(:fp1) { create(:user, :financial_planner) }
    let(:fp2) { create(:user, :financial_planner) }
    let!(:fp1_available_slot) { create(:time_slot, user: fp1, reserved: false, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }
    let!(:fp1_reserved_slot) { create(:time_slot, user: fp1, reserved: true, start_time: next_valid_weekday(weeks_ahead: 2, hour: 10, min: 0)) }
    let!(:fp2_available_slot) { create(:time_slot, user: fp2, reserved: false, start_time: next_valid_weekday(weeks_ahead: 1, hour: 14, min: 0)) }

    context "when no filters are applied" do
      subject { described_class.call }

      it "should return all time slots" do
        expect(subject).to include(fp1_available_slot, fp1_reserved_slot, fp2_available_slot)
      end

      it "should return slots ordered by start_time" do
        expect(subject.to_a).to eq(
          [
            fp1_available_slot,
            fp2_available_slot,
            fp1_reserved_slot
          ]
        )
      end
    end

    context "when filtering by financial_planner_id" do
      subject { described_class.call(financial_planner_id: fp1.id) }

      it "should return only specified FP's slots" do
        expect(subject).to include(fp1_available_slot, fp1_reserved_slot)
        expect(subject).not_to include(fp2_available_slot)
      end
    end

    context "when filtering by is_reserved" do
      context "when is_reserved is true" do
        subject { described_class.call(is_reserved: true) }

        it "should return only reserved slots" do
          expect(subject).to include(fp1_reserved_slot)
          expect(subject).not_to include(fp1_available_slot, fp2_available_slot)
        end
      end

      context "when is_reserved is false" do
        subject { described_class.call(is_reserved: false) }

        it "should return only available slots" do
          expect(subject).to include(fp1_available_slot, fp2_available_slot)
          expect(subject).not_to include(fp1_reserved_slot)
        end
      end
    end

    context "when filtering by both financial_planner_id and is_reserved" do
      subject { described_class.call(financial_planner_id: fp1.id, is_reserved: false) }

      it "should return slots matching both conditions" do
        expect(subject).to include(fp1_available_slot)
        expect(subject).not_to include(fp1_reserved_slot, fp2_available_slot)
      end
    end

    context "when no slots match the filters" do
      subject { described_class.call(financial_planner_id: 99999) }

      it "should return empty result" do
        expect(subject).to be_empty
      end
    end

    context "when no time slots exist" do
      before do
        TimeSlot.destroy_all
      end

      subject { described_class.call }

      it "should return empty result" do
        expect(subject).to be_empty
      end
    end
  end
end
