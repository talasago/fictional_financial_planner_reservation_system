# frozen_string_literal: true

module Api
  class UsersController < ApplicationController
    # POST /api/users
    def create
      user = UseCases::ApplicationServices::Users::CreateUser.call(**user_params.to_h)
      render json: user, status: :created
    rescue UseCases::ApplicationServices::Users::CreateUser::ValidationError => e
      render json: { errors: e.errors.messages }, status: :unprocessable_entity
    rescue ActionController::ParameterMissing => e
      param_name = e.param.to_s
      render json: { error: "必須パラメータ #{param_name} が指定されていません" }, status: :bad_request
    end

    # GET /api/users/me
    def me
      authenticate_request!
      render json: current_user, status: :ok
    end

    # GET /api/users/financial_planners
    def financial_planners
      authenticate_request!
      fps = UseCases::ApplicationServices::Users::ListFinancialPlanners.call
      render json: fps, status: :ok
    end

    private

    def user_params
      params.require(:user).permit(:name, :role)
    end
  end
end
