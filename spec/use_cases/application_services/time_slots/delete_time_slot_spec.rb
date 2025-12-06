# frozen_string_literal: true

require "rails_helper"

RSpec.describe UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot, type: :use_case do
  describe ".call" do
    subject { described_class.call(financial_planner: financial_planner, time_slot_id: time_slot_id) }

    let(:financial_planner) { create(:user, :financial_planner) }

    context "when time slot exists and is not reserved" do
      let!(:time_slot) { create(:time_slot, user: financial_planner) }
      let(:time_slot_id) { time_slot.id }

      it "should delete the time slot", :aggregate_failures do
        expect { subject }.to change(TimeSlot, :count).by(-1)
        expect(TimeSlot.exists?(time_slot.id)).to be(false)
      end
    end

    context "when time slot does not exist" do
      let(:time_slot_id) { 999_999 }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::NotFoundError,
          "予約枠が見つかりません"
        )
      end
    end

    context "when time slot belongs to another financial planner" do
      let(:another_financial_planner) { create(:user, :financial_planner) }
      let!(:time_slot) { create(:time_slot, user: another_financial_planner) }
      let(:time_slot_id) { time_slot.id }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::NotFoundError,
          "予約枠が見つかりません"
        )
      end
    end

    context "when time slot is reserved" do
      let(:customer) { create(:user, :customer) }
      let!(:time_slot) { create(:time_slot, user: financial_planner) }
      let!(:reservation) { Reservation.create_with_time_slot!(customer, time_slot) }
      let(:time_slot_id) { time_slot.id }

      it "should raise ReservedError", :aggregate_failures do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::ReservedError,
          "予約済みの枠は削除できません"
        )
        expect(TimeSlot.exists?(time_slot.id)).to be(true)
      end
    end

    context "when deletion fails" do
      let!(:time_slot) { create(:time_slot, user: financial_planner) }
      let(:time_slot_id) { time_slot.id }

      before do
        allow_any_instance_of(TimeSlot).to receive(:destroy).and_return(false)
      end

      it "should raise DeletionError", :aggregate_failures do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::TimeSlots::DeleteTimeSlot::DeletionError,
          "削除に失敗しました"
        )
        expect(TimeSlot.exists?(time_slot.id)).to be(true)
      end
    end
  end
end
