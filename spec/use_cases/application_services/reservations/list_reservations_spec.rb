require "rails_helper"

RSpec.describe UseCases::ApplicationServices::Reservations::ListReservations, type: :use_case do
  describe ".call" do
    let(:fp) { create(:user, :financial_planner) }

    subject { described_class.call(user: user) }

    context "when user is a customer user" do
      let(:user) { create(:user) }
      let(:time_slot1) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0)) }
      let(:time_slot2) { create(:time_slot, user: fp, start_time: next_valid_weekday(weeks_ahead: 1, hour: 11, min: 0)) }
      let!(:own_reservation) { Reservation.create_with_time_slot!(user, time_slot1) }
      let!(:other_reservation) { Reservation.create_with_time_slot!(create(:user), time_slot2) }

      it "should return only user's own reservations" do
        expect(subject).to include(own_reservation)
        expect(subject).not_to include(other_reservation)
      end
    end

    context "when user is a financial planner" do
      let(:user) { fp }
      let(:other_fp) { create(:user, :financial_planner) }
      let(:time_slot) { create(:time_slot, user: fp) }
      let(:other_time_slot) { create(:time_slot, user: other_fp) }
      let!(:reservation_for_fp_slot) { Reservation.create_with_time_slot!(create(:user), time_slot) }
      let!(:reservation_for_other_fp_slot) { Reservation.create_with_time_slot!(create(:user), other_time_slot) }

      it "should return reservations for FP's time slots" do
        expect(subject).to include(reservation_for_fp_slot)
        expect(subject).not_to include(reservation_for_other_fp_slot)
      end
    end
  end
end
