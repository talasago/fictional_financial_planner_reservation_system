module Api
  class TmpMessagesController < ApplicationController
    def index
      message = TmpMessage.first
      render json: { content: message&.content || "No message found" }
    end
  end
end
