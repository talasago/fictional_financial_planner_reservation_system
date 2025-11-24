# frozen_string_literal: true

module Api
  # ユーザー認証セッションを管理するコントローラー
  # JWTトークンの発行を担当する
  class SessionsController < ApplicationController
    # POST /api/sessions
    def create
      return render(json: { error: "ユーザーIDが必要です" }, status: :bad_request) unless params[:user_id].present?

      user = User.find_by(id: params[:user_id])
      return render(json: { error: "ユーザーが見つかりません" }, status: :not_found) unless user

      render json: {
        token: generate_token(user),
        user: user_response(user)
      }, status: :ok
    end

    private

    def generate_token(user)
      Infrastructure::JwtDecoder.encode({ user_id: user.id })
    end

    def user_response(user)
      {
        id: user.id,
        name: user.name,
        role: user.role
      }
    end
  end
end
