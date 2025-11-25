# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimeSlot, type: :model do
  describe "associations" do
    it { should belong_to(:user) }
    # TODO: タスク3.1でreservationsテーブル作成後に有効化
    xit { should have_one(:reservation) }
  end
end
