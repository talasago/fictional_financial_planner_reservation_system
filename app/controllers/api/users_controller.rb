# frozen_string_literal: true

module Api
  class UsersController < ApplicationController
    # POST /api/users
    # HACK:ユースケース層を介さずに直接Userモデルを操作している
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

    # GET /api/users/me
    def me
      authenticate_request!
      render json: current_user, status: :ok
    end

    # GET /api/users/financial_planners
    def financial_planners
      authenticate_request!
      fps = User.financial_planners
      render json: fps, status: :ok
    end

    private

    def user_params
      params.require(:user).permit(:name, :role)
    end
  end
end
