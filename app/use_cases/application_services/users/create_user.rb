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
          attribute = e.message.match(/is not a valid (\w+)/)&.[](1)&.to_sym || :base
          user.errors.add(attribute, e.message)
          raise ValidationError.new(user.errors), e.message
        end
      end
    end
  end
end
