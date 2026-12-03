require "spec"
require "file_utils"
require "../src/garnet-localization"

private class MemorySource
  def initialize(@text : String)
  end

  def open(& : IO -> T) : T forall T
    yield IO::Memory.new(@text)
  end
end

describe "Garnet::Localization R1 ICU, formatting, pseudo-locale, JSON and PO" do
  it "evaluates ICU plural and select patterns with CLDR plural rules" do
    messages = Garnet::Localization::Messages.new("en", {
      "en" => {
        "apples" => "{count, plural, =0 {No apples} one {# apple} other {# apples}}",
        "invite" => "{gender, select, female {Invite {name} to her party} male {Invite {name} to his party} other {Invite {name} to their party}}",
      },
      "ru" => {
        "apples" => "{count, plural, one {# яблоко} few {# яблока} many {# яблок} other {# яблока}}",
      },
      "ar" => {
        "apples" => "{count, plural, zero {لا تفاح} one {تفاحة} two {تفاحتان} few {# تفاحات} many {# تفاحة} other {# تفاحة}}",
      },
    })

    messages.format("en", "apples", {"count" => "0"}).should eq("No apples")
    messages.format("en", "apples", {"count" => "1"}).should eq("1 apple")
    messages.format("en", "apples", {"count" => "5"}).should eq("5 apples")
    messages.format("en", "invite", {"gender" => "female", "name" => "Ada"}).should eq("Invite Ada to her party")
    messages.format("en", "invite", {"gender" => "other", "name" => "Kai"}).should eq("Invite Kai to their party")

    messages.format("ru", "apples", {"count" => "1"}).should eq("1 яблоко")
    messages.format("ru", "apples", {"count" => "3"}).should eq("3 яблока")
    messages.format("ru", "apples", {"count" => "11"}).should eq("11 яблок")
    messages.format("ru", "apples", {"count" => "21"}).should eq("21 яблоко")

    messages.format("ar", "apples", {"count" => "2"}).should eq("تفاحتان")
    messages.format("ar", "apples", {"count" => "5"}).should eq("5 تفاحات")
    messages.format("ar", "apples", {"count" => "15"}).should eq("15 تفاحة")
  end

  it "formats locale-aware numbers and dates" do
    Garnet::Localization::Format.number(1_234_567.89, "en-US", decimals: 2).should eq("1,234,567.89")
    Garnet::Localization::Format.number(1_234_567.89, "de-DE", decimals: 2).should eq("1.234.567,89")
    Garnet::Localization::Format.number(1_234_567.89, "fr-FR", decimals: 2).should eq("1 234 567,89")

    day = Time.utc(2026, 4, 7)
    Garnet::Localization::Format.date(day, "en-US", :short).should eq("04/07/2026")
    Garnet::Localization::Format.date(day, "de-DE", :short).should eq("07.04.2026")
    Garnet::Localization::Format.date(day, "ja-JP", :long).should eq("2026年4月7日")
    Garnet::Localization::Format.date(day, "fr-FR", :long).should eq("7 avril 2026")
  end

  it "supports pseudo-localization preserving placeholders and markup tags" do
    rendered = Garnet::Localization.pseudo("<b>Hello</b> {player}!")
    rendered.should start_with("[!! <b>")
    rendered.should contain("</b> {player}!")
    rendered.should end_with("!!]")

    messages = Garnet::Localization::Messages.new("en", {"en" => {"greet" => "Hello {name}"}})
    pseudo_out = messages.format("pseudo", "greet", {"name" => "Ada"})
    pseudo_out.should start_with("[!! ")
    pseudo_out.should end_with(" !!]")
  end

  it "loads nested JSON and GNU gettext .po catalogs from Content::Source-like sources and directories" do
    json_en = %({"hud":{"title":"Garnet","play":"Play"}})
    po_fr = Garnet::Localization::CatalogIO.to_po({"hud.title" => "Garnet", "hud.play" => "Jouer"}, "fr")
    parsed_po = Garnet::Localization::CatalogIO.parse_po(po_fr)
    parsed_po["hud.play"].should eq("Jouer")

    messages = Garnet::Localization::Messages.from_sources("en", {
      "en" => MemorySource.new(json_en),
      "fr" => MemorySource.new(po_fr),
    })
    messages.format("en", "hud.play").should eq("Play")
    messages.format("fr", "hud.play").should eq("Jouer")

    dir = File.join(Dir.tempdir, "garnet-l10n-#{Random::Secure.hex(4)}")
    Dir.mkdir_p(dir)
    begin
      File.write(File.join(dir, "en.json"), json_en)
      File.write(File.join(dir, "fr.po"), po_fr)
      from_dir = Garnet::Localization::Messages.from_directory("en", dir)
      from_dir.format("fr", "hud.play").should eq("Jouer")
    ensure
      FileUtils.rm_rf(dir)
    end
  end
end
