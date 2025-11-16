# frozen_string_literal: true

require "rails_helper"

RSpec.describe Infrastructure::JwtDecoder do
  # テスト用の秘密鍵を設定
  let(:secret_key) { "test_secret_key" }

  before do
    allow(Rails.application.credentials).to receive(:secret_key_base).and_return(secret_key)
  end

  describe ".encode" do
    subject { described_class.encode(payload) }

    let(:payload) { { user_id: 1 } }

    it "should return JWT token as String with 3 parts" do
      expect(subject).to be_a(String)
      expect(subject.split(".").length).to eq(3) # JWTは3つの部分から構成される
    end

    it "should generate token with expiration time" do
      decoded = JWT.decode(subject, secret_key, true, { algorithm: "HS256" })
      expiration_time = decoded.first["exp"]

      expect(expiration_time).to be_present
      expect(expiration_time).to be > Time.current.to_i
      expect(expiration_time).to be <= 24.hours.from_now.to_i
    end
  end

  describe ".decode" do
    subject { described_class.decode(token) }

    context "when valid token is provided" do
      let(:payload) { { user_id: 1 } }
      let(:token) { described_class.encode(payload) }

      it "should decode payload correctly" do
        expect(subject).to be_a(Hash)
        expect(subject["user_id"]).to eq(1)
      end

      context "when payload has multiple keys" do
        let(:payload) { { user_id: 1, role: "customer" } }

        it "should return payload with string keys" do
          expect(subject.keys).to all(be_a(String))
          expect(subject["user_id"]).to eq(1)
          expect(subject["role"]).to eq("customer")
        end
      end
    end

    context "when invalid token is provided" do
      let(:token) { "invalid.token.here" }

      it "should raise DecodeError" do
        expect { subject }.to raise_error(Infrastructure::JwtDecoder::DecodeError)
      end

      context "when token is tampered" do
        let(:payload) { { user_id: 1 } }
        let(:token) { described_class.encode(payload) + "tampered" }

        it "should raise DecodeError" do
          expect { subject }.to raise_error(Infrastructure::JwtDecoder::DecodeError)
        end
      end
    end

    context "when expired token is provided" do
      let(:payload) { { user_id: 1 } }
      # 過去の時刻を有効期限として設定
      let(:token) do
        JWT.encode(
          payload.merge(exp: 1.hour.ago.to_i),
          secret_key,
          "HS256"
        )
      end

      it "should raise ExpiredSignatureError" do
        expect { subject }.to raise_error(Infrastructure::JwtDecoder::ExpiredSignatureError)
      end
    end

    context "when nil token is provided" do
      let(:token) { nil }

      it "should raise DecodeError" do
        expect { subject }.to raise_error(Infrastructure::JwtDecoder::DecodeError)
      end
    end

    context "when empty string token is provided" do
      let(:token) { "" }

      it "should raise DecodeError" do
        expect { subject }.to raise_error(Infrastructure::JwtDecoder::DecodeError)
      end
    end
  end
end
