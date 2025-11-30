require "rails_helper"

RSpec.describe Reservation, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    it { should belong_to(:time_slot) }
  end

  describe "validations" do
    describe "#time_slot_must_be_available" do
      let(:user) { create(:user) }
      let(:fp) { create(:user, :financial_planner) }
      let(:time_slot) { create(:time_slot, user: fp, reserved: false) }

      subject { Reservation.new(user: user, time_slot: time_slot) }

      context "when time slot is available" do
        it "should be valid" do
          expect(subject).to be_valid
        end
      end

      context "when time slot is already reserved" do
        before { time_slot.update!(reserved: true) }

        it "should be invalid with appropriate error message" do
          expect(subject).not_to be_valid
          expect(subject.errors[:time_slot]).to include("この時間帯は既に予約されています。別の時間帯をお選びください")
        end
      end
    end
  end

  describe ".create_with_time_slot!" do
    let(:user) { create(:user) }
    let(:fp) { create(:user, :financial_planner) }
    let(:time_slot) { create(:time_slot, user: fp, reserved: false) }

    subject { Reservation.create_with_time_slot!(user, time_slot) }

    context "when time slot is available" do
      it "should create reservation and mark time slot as reserved" do
        expect(subject.time_slot).to eq(time_slot)
        expect(time_slot.reload.reserved).to be true
      end
    end

    context "when time slot is already reserved" do
      before { time_slot.update!(reserved: true) }

      it "should raise TimeSlotNotAvailableError" do
        expect { subject }.to raise_error(Reservation::TimeSlotNotAvailableError, "この予約枠は既に予約されています")
      end

      it "should not create reservation" do
        expect {
          begin
            subject
          rescue Reservation::TimeSlotNotAvailableError
            # エラーを無視
          end
        }.not_to change(Reservation, :count)
      end

      it "should not change time slot reserved status" do
        expect {
          begin
            subject
          rescue Reservation::TimeSlotNotAvailableError
            # エラーを無視
          end
        }.not_to change { time_slot.reload.reserved }
      end
    end

    context "when concurrent reservations attempt for same time_slot" do
      let(:user1) { create(:user) }
      let(:user2) { create(:user) }
      let(:fp) { create(:user, :financial_planner) }
      let(:time_slot) { create(:time_slot, user: fp, reserved: false) }

      it "should prevent double booking" do
        results = []
        threads = []

        2.times do |i|
          threads << Thread.new do
            begin
              user = i == 0 ? user1 : user2
              Reservation.create_with_time_slot!(user, time_slot)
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

  describe "#destroy_and_release_slot!" do
    let(:user) { create(:user) }
    let(:fp) { create(:user, :financial_planner) }
    let(:time_slot) { create(:time_slot, user: fp, reserved: false) }
    let!(:reservation) { Reservation.create_with_time_slot!(user, time_slot) }

    subject { reservation.destroy_and_release_slot! }

    context "when reservation exists" do
      it "should destroy reservation and release time slot" do
        expect {
          subject
        }.to change(Reservation, :count).by(-1)

        expect(time_slot.reload.reserved).to be false
        expect { reservation.reload }.to raise_error(ActiveRecord::RecordNotFound)
      end
    end
  end
end
