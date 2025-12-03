require "rails_helper"

RSpec.describe UseCases::ApplicationServices::Reservations::GetReservation, type: :use_case do
  describe ".call" do
    let(:fp) { create(:user, :financial_planner) }
    let(:time_slot) { create(:time_slot, user: fp) }
    let(:reservation) { Reservation.create_with_time_slot!(reservation_owner, time_slot) }

    subject { described_class.call(user: user, reservation_id: reservation.id) }

    context "when user is a customer user" do
      let(:reservation_owner) { create(:user) }

      context "when accessing own reservation" do
        let(:user) { reservation_owner }

        it "should return the reservation" do
          expect(subject).to eq(reservation)
        end
      end

      context "when accessing other's reservation" do
        let(:user) { create(:user) }

        it "should raise NotFoundError" do
          expect { subject }.to raise_error(described_class::NotFoundError, "指定された予約が見つかりません")
        end
      end
    end

    context "when user is a financial planner" do
      let(:reservation_owner) { create(:user) }

      context "when accessing reservation for own time slot" do
        let(:user) { fp }

        it "should return the reservation" do
          expect(subject).to eq(reservation)
        end
      end

      context "when accessing reservation for other FP's time slot" do
        let(:other_fp) { create(:user, :financial_planner) }
        let(:other_time_slot) { create(:time_slot, user: other_fp) }
        let(:other_reservation) { Reservation.create_with_time_slot!(reservation_owner, other_time_slot) }
        let(:user) { other_fp }

        subject { described_class.call(user: user, reservation_id: reservation.id) }

        it "should raise NotFoundError" do
          expect { subject }.to raise_error(described_class::NotFoundError, "指定された予約が見つかりません")
        end
      end
    end

    context "when reservation does not exist" do
      let(:user) { create(:user) }

      subject { described_class.call(user: user, reservation_id: 99999) }

      it "should raise NotFoundError" do
        expect { subject }.to raise_error(described_class::NotFoundError, "指定された予約が見つかりません")
      end
    end
  end
end
