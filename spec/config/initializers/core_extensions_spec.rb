# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Core Extensions" do
  describe "String#to_boolean" do
    it "should convert 'true' to true" do
      expect("true".to_boolean).to eq(true)
    end

    it "should convert 'false' to false" do
      expect("false".to_boolean).to eq(false)
    end

    it "should return nil for other strings" do
      expect("invalid".to_boolean).to be_nil
      expect("".to_boolean).to be_nil
      expect("TRUE".to_boolean).to be_nil
      expect("1".to_boolean).to be_nil
    end
  end
end
