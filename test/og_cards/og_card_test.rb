require "test_helper"

class OgCardTest < ActiveSupport::TestCase
  include AccountsTestHelper

  test "wrap fits words into lines by measured width and ends with an ellipsis when it runs out" do
    title = "Senior Backend Engineer for Payments Infrastructure and Reliability"
    lines = OgCard::Base.wrap(title, style: :title, width: 500, lines: 2)

    assert_equal 2, lines.size
    assert lines.last.end_with?("…")
    lines.each { |line| assert_operator OgCard::Base.text_width(line, OgCard::Base::FONTS[:title]), :<=, 500 }
    assert_equal ["Short"], OgCard::Base.wrap("Short", style: :title, width: 500, lines: 2)
    assert_equal [], OgCard::Base.wrap(nil, style: :body, width: 500)
  end

  test "wrap cuts a single word that is too wide on its own" do
    line = OgCard::Base.wrap("Supercalifragilisticexpialidocious", style: :title, width: 300).sole

    assert_operator OgCard::Base.text_width(line, OgCard::Base::FONTS[:title]), :<=, 300
  end

  test "wrap leaves enough room for the ellipsis" do
    word = "Headquarters"
    width = OgCard::Base.text_width(word, OgCard::Base::FONTS[:title])
    line = OgCard::Base.wrap("#{word} International", style: :title, width: width).sole

    assert line.end_with?("…")
    assert_operator line.length, :<=, word.length
    assert_operator OgCard::Base.text_width(line, OgCard::Base::FONTS[:title]), :<=, width
  end

  test "company cards omit the role count when no job is public" do
    company = create_company!
    create_job!(company: company, visibility: :members)

    assert_equal "On DevCongress Connect", OgCard::Company.new(company).footer
  end

  test "user text is escaped in the SVG" do
    profile = Developers::Profile.new(name: "<Ada & co>", handle: "ada", headline: "</text><script/>", availability: :open)

    svg = OgCard::Developer.new(profile).svg
    assert_includes svg, "&lt;Ada &amp; co&gt;"
    assert_not_includes svg, "<script/>"
    assert Nokogiri::XML(svg) { |config| config.strict }
  end

  test "the version changes when the record does" do
    profile = Developers::Profile.new(name: "Ada", handle: "ada", availability: :open, updated_at: 1.day.ago, id: 1)
    before = OgCard::Developer.new(profile).version
    profile.updated_at = Time.current

    assert_not_equal before, OgCard::Developer.new(profile).version
  end

  test "job cards identify individual posters and fall back when there is no profile" do
    person = create_profile!(name: "Ada Lovelace", handle: "ada")
    company = Company.new(name: "Personal space", slug: "personal-space", personal_owner: person.user)
    card = OgCard::Job.new(Hiring::JobPost.new(company: company))

    assert_equal "by Ada Lovelace", card.subtitle
    assert_equal "AL", card.avatar.initials
    assert_equal InitialsAvatar.hex_for(person.handle), card.avatar.color

    company.personal_owner = create_user!
    assert_equal "by Personal space", card.subtitle
    assert_equal InitialsAvatar.hex_for(company.slug), card.avatar.color
  end
end
