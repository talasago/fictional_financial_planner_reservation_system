# frozen_string_literal: true

require "rails_helper"

RSpec.describe UseCases::ApplicationServices::Users::ListFinancialPlanners, type: :use_case do
  describe ".call" do
    subject { described_class.call }

    context "when financial planners exist" do
      let!(:fp1) { create(:user, :financial_planner, name: "FP Alice") }
      let!(:fp2) { create(:user, :financial_planner, name: "FP Bob") }
      let!(:customer) { create(:user, :customer, name: "Customer Charlie") }

      it "should return only financial planners", :aggregate_failures do
        expect(subject.count).to eq(2)
        expect(subject.pluck(:id)).to contain_exactly(fp1.id, fp2.id)
        expect(subject.pluck(:id)).not_to include(customer.id)
      end
    end

    context "when no financial planners exist" do
      let!(:customer) { create(:user, :customer) }

      it "should return empty relation" do
        expect(subject).to be_empty
      end
    end
  end
end
