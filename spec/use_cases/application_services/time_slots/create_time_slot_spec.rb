# frozen_string_literal: true

require "rails_helper"

RSpec.describe UseCases::ApplicationServices::TimeSlots::CreateTimeSlot, type: :use_case do
  describe ".call" do
    subject { described_class.call(financial_planner: financial_planner, start_time: start_time) }

    let(:financial_planner) { create(:user, :financial_planner) }

    context "with valid parameters" do
      let(:start_time) { next_valid_weekday(weeks_ahead: 1, hour: 10, min: 0, sec: 0) }

      it "should create a new time slot", :aggregate_failures do
        expect { subject }.to change(TimeSlot, :count).by(1)
        expect(subject).to be_a(TimeSlot)
        expect(subject.start_time).to eq(start_time)
        expect(subject.user).to eq(financial_planner)
        expect(subject.reserved).to be(false)
      end
    end

    context "with invalid parameters" do
      let(:start_time) { nil }

      it "should raise ValidationError with errors object", :aggregate_failures do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::TimeSlots::CreateTimeSlot::ValidationError
        ) do |error|
          expect(error.errors).to be_a(ActiveModel::Errors)
          expect(error.errors.full_messages).to eq([ "Start time を入力してください" ])
        end
      end
    end
  end
end
