require "test_helper"

class AdminNetworkTest < ActionDispatch::IntegrationTest
  include Plutonium::Testing::AuthHelpers
  include AccountsTestHelper

  test "admins can search and curate skills, and inspect user and company records" do
    user = create_user!
    profile = create_profile!(user: user)
    company = create_company!(owner: user, name: "Acme Labs")
    Skill.create!(name: "Ruby")
    Skill.create!(name: "Python")
    admin = Admin.create!(email: "admin@example.com", status: :verified, password_hash: BCrypt::Password.create("password123"))
    login_as(admin, portal: :admin)

    get "/admin/skills", params: {q: {search: "RUBY"}}
    assert_response :success
    assert_select "td", text: "Ruby"
    assert_select "td", text: "Python", count: 0
    post "/admin/skills", params: {skill: {name: "Rust"}}
    assert Skill.exists?(name: "Rust")

    {"/admin/users/#{user.id}" => user.email, "/admin/developers/profiles/#{profile.to_param}" => profile.name,
     "/admin/companies/#{company.to_param}" => company.name, "/admin/admins/#{admin.id}" => admin.email}.each do |path, label|
      get path
      assert_response :success
      assert_includes response.body, label
    end

    get "/admin/developers/profiles/new"
    assert_response :success
    get "/admin/companies/new"
    assert_response :success
    get "/admin/users/new"
    assert_response :success
    get "/admin/admins/new"
    assert_response :success
  end

  test "admins can review projects, credits, follows and endorsements" do
    ada = create_profile!(name: "Ada Lovelace", handle: "ada")
    kwame = create_profile!(name: "Kwame Mensah", handle: "kwame")
    ada.outgoing_follows.create!(followee: kwame)
    kwame.outgoing_follows.create!(followee: ada)
    ruby = kwame.profile_skills.create!(skill: Skill.create!(name: "Ruby"))
    endorsement = ruby.endorsements.create!(endorser: ada)
    project = Showcase::Project.create!(owner: ada, title: "Harbour")
    credit = project.contributors.create!(profile: kwame)

    admin = Admin.create!(email: "admin@example.com", status: :verified, password_hash: BCrypt::Password.create("password123"))
    login_as(admin, portal: :admin)

    %w[/admin/showcase/projects /admin/showcase/project_contributors /admin/network/follows /admin/network/endorsements].each do |path|
      get path
      assert_response :success, path
    end
    get "/admin/showcase/projects/#{project.id}"
    assert_includes response.body, "Harbour"
    get "/admin/showcase/project_contributors/#{credit.id}"
    assert_includes response.body, "Kwame Mensah"
    patch "/admin/showcase/project_contributors/#{credit.id}", params: {showcase_project_contributor: {role: "Maintainer"}}
    assert_equal "Maintainer", credit.reload.role

    # Admins can hide a project and remove an endorsement.
    patch "/admin/showcase/projects/#{project.id}", params: {showcase_project: {visibility: "hidden"}}
    assert project.reload.visible_to_hidden?
    delete "/admin/network/endorsements/#{endorsement.id}"
    assert_equal 0, ruby.reload.endorsements_count
  end
end
