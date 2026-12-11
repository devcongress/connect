require "test_helper"
require Rails.root.join("lib/omniauth/strategies/slack_openid")

class SlackOpenidTest < ActiveSupport::TestCase
  Response = Struct.new(:parsed)
  Token = Struct.new(:response, :requests) do
    def post(path)
      requests << path
      response
    end
  end

  test "reads Slack identity claims in one userInfo request" do
    strategy = strategy_for(
      "ok" => true,
      "https://slack.com/user_id" => "U123",
      "https://slack.com/team_id" => "T456",
      "email" => "ada@example.com",
      "name" => "Ada Lovelace",
      "picture" => "https://example.com/ada.png"
    )

    assert_equal "U123", strategy.uid
    assert_equal "ada@example.com", strategy.info[:email]
    assert_equal "Ada Lovelace", strategy.info[:name]
    assert_equal "https://example.com/ada.png", strategy.info[:image]
    assert_equal "T456", strategy.extra[:raw_info]["https://slack.com/team_id"]
    assert_equal ["/api/openid.connect.userInfo"], strategy.access_token.requests
  end

  test "rejects userInfo responses that Slack flags as invalid" do
    strategy = strategy_for("ok" => false, "error" => "invalid_auth")

    error = assert_raises(OmniAuth::Strategies::OAuth2::CallbackError) { strategy.raw_info }

    assert_equal :invalid_credentials, error.error
    assert_equal "invalid_auth", error.error_reason
  end

  private

  def strategy_for(claims)
    OmniAuth::Strategies::SlackOpenid.new(nil).tap do |strategy|
      strategy.access_token = Token.new(Response.new(claims), [])
    end
  end
end
