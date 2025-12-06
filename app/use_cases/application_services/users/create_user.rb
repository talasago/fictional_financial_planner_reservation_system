# frozen_string_literal: true

module UseCases
  module ApplicationServices
    module Users
      class CreateUser
        class ValidationError < StandardError
          attr_reader :errors

          def initialize(errors)
            @errors = errors
            super
          end
        end

        def self.call(**user_params)
          user = User.new(**user_params)

          if user.save
            user
          else
            raise ValidationError.new(user.errors), user.errors.full_messages.join(", ")
          end
        rescue ArgumentError => e
          # Handle enum validation errors
          # Extract attribute name from error message: "'value' is not a valid role" -> :role
          user = User.new
          # steep:ignore:start
          if e.message.match?(/is not a valid (\w+)/)
            attribute = e.message.match(/is not a valid (\w+)/)[1].to_sym
            invalid_value = e.message.match(/'([^']+)'/)[1]
            user.errors.add(attribute, "#{invalid_value} は無効な値です")
          else
            user.errors.add(:base, e.message)
          end
          # steep:ignore:end
          raise ValidationError.new(user.errors), user.errors.full_messages.join(", ")
        end
      end
    end
  end
end
