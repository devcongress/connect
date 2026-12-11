require "test_helper"

class BackendRenderingTest < ActionView::TestCase
  include SiteHelper
  include SeoHelper

  test "optional markdown and structured data can be omitted" do
    assert_nil render_markdown(" ")
    structured_data(nil)
    assert_not content_for?(:structured_data)
  end

  test "an absent file renders as text without a download link" do
    render PrivateFileLink.new(attachment: nil, empty: "No file")
    assert_select "span", text: "No file"
    assert_select "a", count: 0
  end

  test "an absent public record renders as text without a link" do
    render PublicPageLink.new(record: nil)
    assert_select "span", text: "None"
    assert_select "a", count: 0
  end

  test "an unbranded portal rail does not render a home link" do
    render PortalIconRail.new

    assert_select "aside#sidebar-navigation"
    assert_select "a[aria-label='DevCongress Connect home']", count: 0
  end

  test "a resource controller must supply its own authenticated user" do
    error = assert_raises(NotImplementedError) { ResourceController.new.send(:current_user) }

    assert_match(/must return a non nil value/, error.message)
  end

  test "optional company years and project labels format without placeholder text" do
    founded_year = CompanyDefinition.defined_displays.fetch(:founded_year).fetch(:options).fetch(:formatter)
    project_title = Showcase::ProjectContributorDefinition.defined_columns.fetch(:project).fetch(:options).fetch(:formatter)

    assert_equal "2024", founded_year.call(2024)
    assert_nil founded_year.call(nil)
    assert_equal "Harbour", project_title.call(Showcase::Project.new(title: "Harbour"))
    assert_nil project_title.call(nil)
  end
end
