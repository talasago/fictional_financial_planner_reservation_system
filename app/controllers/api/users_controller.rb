# frozen_string_literal: true

module Api
  class UsersController < ApplicationController
    # POST /api/users
    def create
      user = User.new(user_params)

      if user.save
        render json: user, status: :created
      else
        render json: { errors: user.errors.messages }, status: :unprocessable_entity
      end
    rescue ArgumentError => e
      render json: { errors: { role: [ e.message ] } }, status: :unprocessable_entity
    rescue ActionController::ParameterMissing => e
      render json: { error: e.message }, status: :bad_request
    end

    private

    def user_params
      params.require(:user).permit(:name, :role)
    end
  end
end
