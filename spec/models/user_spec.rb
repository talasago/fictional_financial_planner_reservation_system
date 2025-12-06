require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'バリデーション' do
    describe 'error messages' do
      context 'when name is blank' do
        subject { User.new(name: '', role: :customer) }

        it 'should return Japanese error message' do
          subject.valid?
          expect(subject.errors.messages[:name]).to include('を入力してください')
        end
      end

      context 'when name exceeds 100 characters' do
        subject { User.new(name: 'a' * 101, role: :customer) }

        it 'should return Japanese error message' do
          subject.valid?
          expect(subject.errors.messages[:name]).to include('は100文字以内で入力してください')
        end
      end

      context 'when role is blank' do
        subject { User.new(name: 'Test User', role: nil) }

        it 'should return Japanese error message' do
          subject.valid?
          expect(subject.errors.messages[:role]).to include('を入力してください')
        end
      end
    end
  end

  describe 'enum' do
    it { should define_enum_for(:role).with_values(customer: 0, financial_planner: 1) }

    describe 'デフォルト値' do
      subject { User.create!(name: 'Test User') }

      it 'should default to customer' do
        expect(subject.role).to eq('customer')
      end
    end
  end

  describe 'スコープ' do
    before do
      @customer1 = User.create!(name: 'Customer 1', role: :customer)
      @customer2 = User.create!(name: 'Customer 2', role: :customer)
      @fp1 = User.create!(name: 'FP 1', role: :financial_planner)
      @fp2 = User.create!(name: 'FP 2', role: :financial_planner)
    end

    describe '.financial_planners' do
      subject { User.financial_planners }

      it 'should return only financial planners' do
        expect(subject).to contain_exactly(@fp1, @fp2)
      end
    end

    describe '.customers' do
      subject { User.customers }

      it 'should return only customers' do
        expect(subject).to contain_exactly(@customer1, @customer2)
      end
    end
  end

  describe 'アソシエーション' do
    it { should have_many(:reservations).dependent(:destroy) }
    it { should have_many(:time_slots).dependent(:destroy) }
  end
end
