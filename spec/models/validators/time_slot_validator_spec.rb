# frozen_string_literal: true

require "rails_helper"
require Rails.root.join("app/models/validators/time_slot_validator")

RSpec.describe TimeSlotValidator do
  subject(:validator) { described_class.new }

  let(:time_slot) { build(:time_slot, start_time: start_time) }

  describe "#validate" do
    context "when start_time is valid" do
      let(:start_time) { Time.zone.local(2025, 11, 26, 10, 0) } # 有効な時間（平日10:00）

      it "does not add any errors" do
        validator.validate(time_slot)
        expect(time_slot.errors[:start_time]).to be_empty
      end
    end

    context "when start_time is invalid" do
      let(:start_time) { Time.zone.local(2025, 11, 30, 10, 0) } # 無効な時間（日曜日）

      it "adds an error message" do
        validator.validate(time_slot)
        expect(time_slot.errors[:start_time]).to be_present
      end
    end
  end
end
