require "rails_helper"

RSpec.describe UseCases::ApplicationServices::Reservations::CreateReservation, type: :use_case do
  describe ".call" do
    let(:user) { create(:user) }
    let(:fp) { create(:user, :financial_planner) }
    let(:time_slot) { create(:time_slot, user: fp, reserved: false) }

    subject { described_class.call(user: user, time_slot_id: time_slot.id) }

    context "when successful reservation" do
      it "should apply pessimistic lock to time_slot" do
        expect(TimeSlot).to receive(:lock).and_return(TimeSlot.where(id: time_slot.id))
        subject
      end

      it "should delegate to Reservation.create_with_time_slot!" do
        expect(Reservation).to receive(:create_with_time_slot!).with(user, time_slot).and_call_original
        subject
      end
    end

    context "when time slot does not exist" do
      subject { described_class.call(user: user, time_slot_id: 99999) }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(described_class::NotFoundError, "指定された予約枠が見つかりません")
      end
    end

    context "when concurrent reservations attempt for same time_slot" do
      let(:user1) { create(:user) }
      let(:user2) { create(:user) }

      it "should prevent double booking with pessimistic lock" do
        results = []
        threads = []

        2.times do |i|
          threads << Thread.new do
            begin
              current_user = i == 0 ? user1 : user2
              described_class.call(user: current_user, time_slot_id: time_slot.id)
              results << :success
            rescue Reservation::TimeSlotNotAvailableError
              results << :failure
            end
          end
        end

        threads.each(&:join)

        # 期待: 1つだけ成功、1つは失敗
        expect(results.count(:success)).to eq(1)
        expect(results.count(:failure)).to eq(1)
        expect(Reservation.count).to eq(1)
        expect(time_slot.reload.reserved).to be true
      end
    end
  end
end
