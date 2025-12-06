# frozen_string_literal: true

module UseCases
  module ApplicationServices
    module Users
      class ListFinancialPlanners
        def self.call
          User.financial_planners
        end
      end
    end
  end
end
