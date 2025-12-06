# frozen_string_literal: true

require "rails_helper"

RSpec.describe UseCases::ApplicationServices::Users::CreateUser, type: :use_case do
  describe ".call" do
    subject { described_class.call(name: name, role: role) }

    context "with valid parameters" do
      let(:name) { "John Doe" }
      let(:role) { "customer" }

      it "should create a new user", :aggregate_failures do
        expect { subject }.to change(User, :count).by(1)
        expect(subject).to be_a(User)
        expect(subject.name).to eq(name)
        expect(subject.role).to eq(role)
      end
    end

    context "with financial_planner role" do
      let(:name) { "Jane Smith" }
      let(:role) { "financial_planner" }

      it "should create a financial planner user", :aggregate_failures do
        expect { subject }.to change(User.financial_planners, :count).by(1)
        expect(subject.role).to eq("financial_planner")
      end
    end

    context "with invalid name" do
      let(:name) { "" }
      let(:role) { "customer" }

      it "should raise ValidationError", :aggregate_failures do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::Users::CreateUser::ValidationError
        ) do |error|
          expect(error.errors.messages[:name]).to include("can't be blank")
        end
      end
    end

    context "with invalid role" do
      let(:name) { "John Doe" }
      let(:role) { "invalid_role" }

      it "should raise ValidationError", :aggregate_failures do
        expect { subject }.to raise_error(
          UseCases::ApplicationServices::Users::CreateUser::ValidationError
        ) do |error|
          expect(error.errors.messages[:role]).to include("'invalid_role' is not a valid role")
        end
      end
    end

    context "with invalid name value" do
      let(:role) { "customer" }

      where(:case_name, :name_value) do
        [
          [ "name is empty string", "" ],
          [ "name is blank string", "   " ],
          [ "name is nil", nil ]
        ]
      end

      with_them do
        let(:name) { name_value }

        it "should raise ValidationError", :aggregate_failures do
          expect { subject }.to raise_error(
            UseCases::ApplicationServices::Users::CreateUser::ValidationError
          ) do |error|
            expect(error.errors.messages[:name]).to include("can't be blank")
          end
        end
      end
    end
  end
end
