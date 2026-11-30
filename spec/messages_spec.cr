require "spec"
require "../src/garnet-localization"

describe Garnet::Localization::Messages do
  it "resolves a locale through its parents and default catalog with named substitutions" do
    messages = Garnet::Localization::Messages.new("en", {
      "en"      => {"exit" => "Exit", "welcome" => "Welcome, {name}"},
      "zh-Hant" => {"exit" => "離開"},
    })
    messages.format("zh_Hant_TW", "exit").should eq("離開")
    messages.format("zh_Hant_TW", "welcome", {"name" => "Ari"}).should eq("Welcome, Ari")
    expect_raises(KeyError) { messages.format("en", "welcome") }
  end
end

it "roots localization errors in Garnet::Error" do
  Garnet::Localization::Error.new.should be_a(Garnet::Error)
end
