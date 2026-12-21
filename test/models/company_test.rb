require "test_helper"

class CompanyTest < ActiveSupport::TestCase
  include AccountsTestHelper

  test "derives a slug from the name" do
    assert_equal "acme-labs", Company.create!(name: "Acme Labs").slug
  end

  test "uses the slug in URLs" do
    company = Company.create!(name: "Acme Labs")
    assert_equal "acme-labs", company.to_param
  end

  test "accepts optional organization profile details" do
    company = Company.new(
      name: "Acme Labs",
      tagline: "Infrastructure for growing teams",
      organization_type: "business",
      industry: "Developer tools",
      founded_year: 2018,
      github_url: "https://github.com/acme",
      linkedin_url: "https://www.linkedin.com/company/acme",
      x_url: "https://x.com/acme"
    )

    assert company.valid?
    assert_equal "Business", company.organization_type_label
  end

  test "rejects unknown organization types and impossible founding years" do
    company = Company.new(name: "Acme Labs", organization_type: "startup", founded_year: Date.current.year + 1)

    assert_not company.valid?
    assert_includes company.errors[:organization_type], "is not included in the list"
    assert_includes company.errors[:founded_year], "must be between 1000 and #{Date.current.year}"
  end

  test "validates company profile links" do
    company = Company.new(name: "Acme Labs", github_url: "github", linkedin_url: "linkedin", x_url: "x")

    assert_not company.valid?
    assert company.errors[:github_url].any?
    assert company.errors[:linkedin_url].any?
    assert company.errors[:x_url].any?
  end

  test "lists canonical skills as technologies without duplicates" do
    company = Company.create!(name: "Acme Labs")
    ruby = Skill.create!(name: "Ruby")

    company.technologies << ruby

    assert_equal [ruby], company.technologies
    assert_not company.company_technologies.build(skill: ruby).valid?
  end

  test "personal posting spaces require a developer profile" do
    user = create_user!

    assert_no_difference("Company.count") do
      assert_raises(ArgumentError) { Company.personal_for!(user) }
    end
  end

  test "personal posting spaces avoid occupied URLs and keep their owner on repeated setup" do
    profile = create_profile!(handle: "ada")
    organization = Company.create!(name: "Existing Company", slug: "ada-personal")

    personal = Company.personal_for!(profile.user)

    assert_match(/\Aada-personal-[a-z0-9]{4}\z/, personal.slug)
    assert_equal organization, Company.find_by!(slug: "ada-personal")
    assert_equal profile.user, personal.personal_owner
    assert personal.company_users.sole.owner?
    assert_no_difference("Company.count") do
      assert_equal personal, Company.personal_for!(profile.user)
    end

    profile.update!(other_names: "Byron")
    assert_equal "Ada Byron (personal)", personal.reload.to_label
  end

  test "search matches the description case-insensitively and trims the query" do
    company = Company.create!(name: "Acme Labs", description: "Remote engineering")
    Company.create!(name: "Other Labs", description: "On-site engineering")

    assert_equal [company], Company.search(" REMOTE ").to_a
  end
end
