# frozen_string_literal: true

class String
  def to_boolean
    case self
    when "true" then true
    when "false" then false
    else nil
    end
  end
end
