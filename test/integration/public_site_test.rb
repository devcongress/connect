require "test_helper"

class PublicSiteTest < ActionDispatch::IntegrationTest
  include Plutonium::Testing::AuthHelpers
  include AccountsTestHelper

  setup do
    @public = create_profile!(name: "Pat Public", handle: "pat", visibility: :everyone, contact_email: "pat@example.com",
      contact_visibility: :members, availability: :looking, remote_ok: true, country: "Ghana")
    @members = create_profile!(name: "Mo Members", handle: "momo", visibility: :members, contact_email: "mo@example.com",
      contact_visibility: :everyone, country: "Nigeria")
    @hidden = create_profile!(name: "Hal Hidden", handle: "hal", visibility: :hidden)
    @elixir = Skill.create!(name: "Elixir", category: "Languages", description: "Elixir is a functional language for reliable, concurrent systems.")
    @public.profile_skills.create!(skill: @elixir)

    @company = create_company!(name: "Acme Labs")
    @public_job = create_job!(company: @company, title: "Public Role", apply_url: "https://acme.test/apply")
    @members_job = create_job!(company: @company, title: "Members Role", visibility: :members)
    create_job!(company: @company, title: "Draft Role", published: false)
    create_job!(company: @company, title: "Filled Role").mark_filled!
  end

  test "guests see only public profiles" do
    get "/devs"
    assert_response :success
    assert_includes response.body, "Pat Public"
    assert_not_includes response.body, "Mo Members"
    assert_not_includes response.body, "Hal Hidden"

    get "/@pat"
    assert_response :success
    get "/@momo"
    assert_response :not_found
    get "/@hal"
    assert_response :not_found
  end

  test "members also see members-only profiles, never hidden ones" do
    login_user(create_user!)

    get "/devs"
    assert_includes response.body, "Mo Members"
    assert_not_includes response.body, "Hal Hidden"

    get "/@momo"
    assert_response :success
    get "/@hal"
    assert_response :not_found
  end

  test "owners can always see their own profile" do
    login_user(@hidden.user)

    get "/@hal"
    assert_response :success
    assert_includes response.body, "only you can see it"
  end

  test "contact details follow the contact visibility setting" do
    get "/@pat"
    assert_not_includes response.body, "pat@example.com"
    assert_includes response.body, "to see contact details"

    login_user(create_user!)
    get "/@pat"
    assert_includes response.body, "pat@example.com"
    get "/@momo"
    assert_includes response.body, "mo@example.com"
  end

  test "directory search and filters" do
    get "/devs", params: {q: "elixir"}
    assert_includes response.body, "Pat Public"

    login_user(create_user!)
    get "/devs", params: {country: "Nigeria"}
    assert_includes response.body, "Mo Members"
    assert_not_includes response.body, "Pat Public"

    get "/devs", params: {availability: "looking", remote: "1"}
    assert_includes response.body, "Pat Public"
    assert_not_includes response.body, "Mo Members"

    get "/devs", params: {skill: "elixir"}
    assert_includes response.body, "Pat Public"
    assert_not_includes response.body, "Mo Members"
  end

  test "skill filter can require experience-backed evidence" do
    experienced = create_profile!(name: "Eva Experienced", handle: "eva", visibility: :everyone)
    experienced_skill = experienced.profile_skills.create!(skill: @elixir)
    experience = experienced.experiences.create!(title: "Engineer", company_name: "Acme", started_on: Date.new(2020, 1, 1))
    experience.profile_skills << experienced_skill

    get "/devs", params: {skill: "elixir"}
    assert_includes response.body, "Pat Public"
    assert_includes response.body, "Eva Experienced"

    get "/devs", params: {skill: "elixir", experience: "1"}
    assert_not_includes response.body, "Pat Public"
    assert_includes response.body, "Eva Experienced"
    assert_select "input[name=experience][value='1'][checked]"
  end

  test "skill pages explain the skill and remain visible with no matches" do
    get "/devs", params: {skill: "elixir"}

    assert_response :success
    assert_select "h1", "Elixir"
    assert_includes response.body, @elixir.description
    assert_select "title", "Elixir developers and companies · DevCongress Connect"
    assert_select "meta[name=description][content=?]", @elixir.description
    assert_select "link[rel=canonical][href='http://www.example.com/technical-skills/elixir']"
    assert_select "meta[name=robots][content=noindex]"

    get "/technical-skills/elixir", params: {country: "Nowhere"}

    assert_response :success
    assert_select "h1", "Elixir"
    assert_includes response.body, @elixir.description
    assert_includes response.body, "No one matches that yet."
  end

  test "unknown skills have an intentional not-found state" do
    get "/technical-skills/not-a-real-skill"
    assert_response :not_found

    get "/devs", params: {skill: "not-a-real-skill"}
    assert_response :not_found
  end

  test "skill pages list organization profiles that use the technology" do
    @company.technologies << @elixir
    personal = Company.personal_for!(@public.user)
    personal.technologies << @elixir

    get "/technical-skills/elixir"

    assert_response :success
    assert_select "section.dc-container" do
      assert_select "[role=tablist]" do
        assert_select "a[role=tab][aria-selected=true]", text: /Developers/
        assert_select "a[role=tab][aria-selected=false][href*='tab=companies']", text: /Companies/
      end
      assert_select ".dc-tabs-row > a", text: "Clear filters"
      assert_select "#developers-results[role=tabpanel]"
      assert_not_includes response.body, "1 developer match"
      assert_select "a[href='/companies/acme-labs']", count: 0
    end

    get "/technical-skills/elixir", params: {tab: "companies"}

    assert_response :success
    assert_select "section.dc-container" do
      assert_select "a[role=tab][aria-selected=true]", text: /Companies/
      assert_select ".dc-tabs-row > a", text: "Clear filters"
      assert_select "#companies-results[role=tabpanel]" do
        assert_select "a[href='/companies/acme-labs']", text: /Acme Labs/
      end
      assert_not_includes response.body, "1 company uses Elixir"
      assert_select "a[href='/companies/#{personal.slug}']", count: 0
    end
  end

  test "curated skill pages link to resources and reference companies using the skill" do
    react = Skill.create!(
      name: "React",
      category: "Frontend",
      description: "React builds component-based interfaces.",
      website_url: "https://react.dev/",
      source_url: "https://github.com/react/react",
      why_description: "React's component model helps teams build complex interfaces.",
      company_examples: [{"name" => "Shopify", "url" => "https://shopify.dev/docs/api/hydrogen-react/latest"}],
      content_curated: true
    )

    get "/technical-skills/#{react.slug}"

    assert_response :success
    assert_select "a[href='https://react.dev/']", "Official website ↗"
    assert_select "a[href='https://github.com/react/react']", "GitHub ↗"
    assert_select "h1 + p + p", text: /#{Regexp.escape(react.why_description)}.*Companies using React include/m do
      assert_select "a[href='https://shopify.dev/docs/api/hydrogen-react/latest']", "Shopify ↗"
    end
    assert_select "h2", count: 0
    assert_select "meta[name=robots]", count: 0
  end

  test "user-written markdown can't inject markup" do
    @public.update!(bio: "Hello <script>alert(1)</script> **world**")
    get "/@pat"
    assert_includes response.body, "<strong>world</strong>"
    assert_not_includes response.body, "<script>alert(1)</script>"
  end

  test "experience entries show the profile skills used there" do
    experience = @public.experiences.create!(title: "Engineer", company_name: "Acme", started_on: Date.new(2020, 1, 1))
    experience.profile_skills << @public.profile_skills.sole

    get "/@pat"

    assert_select ".experience-skills[aria-label=?]", "Skills used in Engineer at Acme" do
      assert_select "a[href=?]", "/technical-skills/elixir", text: "Elixir"
    end
  end

  test "guests see only public, active jobs" do
    get "/jobs"
    assert_response :success
    assert_includes response.body, "Public Role"
    %w[Members\ Role Draft\ Role Filled\ Role].each { |title| assert_not_includes response.body, title }

    get "/jobs/#{@public_job.to_param}"
    assert_response :success
    assert_includes response.body, "Log in to apply"
    assert_includes response.body, "https://acme.test/apply"

    get "/jobs/#{@members_job.to_param}"
    assert_response :not_found
  end

  test "job filters each exclude postings that differ only on that filter" do
    attributes = {
      description: "Build distributed systems.", employment_type: :part_time,
      seniority: :senior, country: "Ghana", remote_ok: true
    }
    matching_job = create_job!(company: @company, title: "Matching Role", **attributes)
    filters = [
      [{q: "DISTRIBUTED SYSTEMS"}, {description: "Build web interfaces."}],
      [{type: "part_time"}, {employment_type: :full_time}],
      [{seniority: "senior"}, {seniority: :junior}],
      [{country: "Ghana"}, {country: "Nigeria"}],
      [{remote: "1"}, {remote_ok: false}]
    ]

    filters.each_with_index do |(params, difference), index|
      decoy = create_job!(company: @company, title: "Other Role #{index}", **attributes.merge(difference))

      get("/jobs", params:)

      assert_response :success
      assert_select "a[href=?]", public_job_path(matching_job)
      assert_select "a[href=?]", public_job_path(decoy), count: 0
    end
  end

  test "members see members-only jobs and the right way to apply" do
    user = create_user!
    login_user(user)

    get "/jobs"
    assert_includes response.body, "Members Role"

    get "/jobs/#{@members_job.to_param}"
    assert_response :success
    assert_includes response.body, "Create a developer profile to apply"

    profile = create_profile!(user:, handle: "applicant")
    get "/jobs/#{@public_job.to_param}"
    assert_select "a[href='/developer/applicant/hiring/job_posts/#{@public_job.to_param}/record_actions/apply']", "Apply with your profile"

    @public_job.job_applications.create!(profile:)
    get "/jobs/#{@public_job.to_param}"
    assert_includes response.body, "View your application"
  end

  test "company pages list only the jobs the viewer can see" do
    get "/companies/acme-labs"
    assert_response :success
    assert_includes response.body, "Public Role"
    assert_not_includes response.body, "Members Role"

    get "/companies/nope"
    assert_response :not_found
  end

  test "company directory lists organizations and excludes personal posting spaces" do
    @company.update!(description: "Builds useful tools.", city: "Accra", country: "Ghana", website: "https://acme.test")
    quiet = create_company!(name: "Quiet Works")
    quiet.update!(description: "A distributed product studio.", city: "Lagos", country: "Nigeria")
    personal = Company.personal_for!(@public.user)

    get "/companies"

    assert_response :success
    assert_select "h1", "Companies"
    assert_select "a[href='/companies/#{@company.slug}']"
    assert_select "a[href='/companies/#{quiet.slug}']"
    assert_select "a[href='/companies/#{personal.slug}']", count: 0
    assert_select "p", text: "2 companies"
    assert_includes response.body, "1 open job"

    get "/companies", params: {q: "acme"}
    assert_includes response.body, "Acme Labs"
    assert_not_includes response.body, "Quiet Works"

    get "/companies", params: {country: "Nigeria"}
    assert_includes response.body, "Quiet Works"
    assert_not_includes response.body, "Acme Labs"

    login_user(create_user!)
    get "/companies", params: {q: "acme"}
    assert_includes response.body, "2 open jobs"
  end

  test "the landing page company count links to the same organizations as the directory" do
    Company.personal_for!(@public.user)

    get "/"

    assert_select "a.dc-box[href='/companies']" do
      assert_select "span", text: Company.organizations.count.to_s
      assert_select "span", text: "Companies"
    end
    assert_select "nav[aria-label='Primary'] a[href='/companies']", text: "Companies", minimum: 1
  end

  test "company pages show organization profile details and social links" do
    ruby = Skill.find_or_create_by!(name: "Ruby")
    postgresql = Skill.find_or_create_by!(name: "PostgreSQL")
    @company.update!(
      tagline: "Infrastructure for growing teams",
      organization_type: "business",
      industry: "Developer tools",
      founded_year: 2018,
      github_url: "https://github.com/acme",
      linkedin_url: "https://linkedin.com/company/acme",
      x_url: "https://x.com/acme"
    )
    @company.technologies = [ruby, postgresql]

    get "/companies/acme-labs"

    assert_response :success
    assert_includes response.body, "Infrastructure for growing teams"
    assert_includes response.body, "Developer tools"
    assert_includes response.body, "Founded 2018"
    assert_select "a[href='https://github.com/acme']", text: /GitHub/
    assert_select "a[href='https://linkedin.com/company/acme']", text: /LinkedIn/
    assert_select "a[href='https://x.com/acme']", text: /X/
    assert_select "h2", text: "Technologies"
    assert_select "ul[aria-label='Technologies used by Acme Labs']" do
      assert_select "a[href='/technical-skills/postgresql']", text: "PostgreSQL"
      assert_select "a[href='/technical-skills/ruby']", text: "Ruby"
    end
  end

  test "company logos are shown on profiles and served from a public image endpoint" do
    image = Rails.root.join("app/assets/images/brand/devcongress-dev-square.png")
    @company.logo = Rack::Test::UploadedFile.new(image, "image/png")
    @company.save!

    assert_equal public_company_logo_path(slug: @company.slug, v: @company.logo_attachment.updated_at.to_i), @company.logo.url

    get "/companies/acme-labs"
    assert_select "img[alt='Acme Labs logo'][src^='/companies/acme-labs/logo?v=']"

    get "/companies/acme-labs/logo"
    assert_response :success
    assert_equal "image/png", response.media_type
    assert_includes response.headers["Cache-Control"], "public"
    assert_includes response.headers["Cache-Control"], "max-age=31536000"
    assert_includes response.headers["Cache-Control"], "immutable"
  end

  test "a company without a logo has no public logo image" do
    get public_company_logo_path(slug: @company.slug)

    assert_response :not_found
  end

  test "a logo on an unsaved company does not point to the public endpoint" do
    draft = Company.new(name: "Draft company")
    image = Rails.root.join("app/assets/images/brand/devcongress-dev-square.png")
    draft.logo = Rack::Test::UploadedFile.new(image, "image/png")

    assert_nil CompanyLogoUploader::Attacher.new.url
    assert_not draft.logo.url.to_s.start_with?("/companies/")
    assert draft.logo.attached?
  end

  test "the landing page only shows what the viewer can see" do
    get "/"
    assert_includes response.body, "Pat Public"
    assert_not_includes response.body, "Mo Members"
    assert_includes response.body, "Public Role"
    assert_not_includes response.body, "Members Role"
    assert_select "a[href='/@pat']"
  end

  test "support links use the stable DevCongress donation path" do
    get "/"

    assert_response :success
    assert_select "a[href='https://devcongress.org/donate']", text: "Support us", count: 3
    assert_not_includes response.body, "paystack.shop/pay/devcongress-meetup"
  end
end
