# Feature scenario coverage

Use this checklist alongside the [test commands](../README.md#testing). A scenario
is covered when a test asserts its outcome, including important denied or
invalid cases. The Chromium JavaScript report helps find code the browser suite
didn't exercise; it can't tell us whether the right behavior was asserted.

| Feature | Playwright verifies | Rails verifies |
| --- | --- | --- |
| Navigation and public discovery | [`public-site`](../test/e2e/public-site.spec.mjs): mobile menu stays open on Tab, closes on Escape and navigates; Copy link writes the profile URL and briefly confirms it. [`accounts`](../test/e2e/accounts.spec.mjs): context switcher stays open on Tab, closes on Escape and outside clicks, and keeps working after navigating to another portal through Turbo | [`home_controller`](../test/controllers/home_controller_test.rb), [`public_site`](../test/integration/public_site_test.rb): homepage rotation, directory search and filters, skill pages and empty states, companies and profile/contact visibility. [`seo`](../test/integration/seo_test.rb), [`og_images`](../test/integration/og_images_test.rb), [`sitemap`](../test/integration/sitemap_test.rb): metadata, previews and exclusion of private records |
| Accounts and onboarding | [`accounts`](../test/e2e/accounts.spec.mjs): guests are redirected; wrong passwords are rejected; first sign-in opens onboarding; each role toggles its fields; developer-only and company-only submissions open the respective portal; guests get a 404 for the hidden profile | [`onboarding`](../test/integration/onboarding_test.rb): defaults, both roles, no role, invalid inputs, and adding a second role later. [`social_sign_in`](../test/integration/social_sign_in_test.rb), [`welcome_email`](../test/integration/welcome_email_test.rb): provider linking and rejection, verification and welcome mail |
| Developer profile | [`community`](../test/e2e/community.spec.mjs): owner edits a headline and a guest sees the updated public page | [`developer_portal`](../test/integration/developer_portal_test.rb), [`forms`](../test/integration/forms_test.rb): cross-profile restrictions, experience, skills, form inputs and validation |
| Company profile and team | [`hiring`](../test/e2e/hiring.spec.mjs): owner sends, resends and cancels recruiter invites; seeded links support signing in or creating an account; mismatched signup passwords are rejected; recruiters gain company access without the Invite action; used, expired and cancelled links are rejected | [`forms`](../test/integration/forms_test.rb): editing company details and excluding organization fields for personal posting spaces. [`company_team`](../test/integration/company_team_test.rb), [`portal_access`](../test/integration/portal_access_test.rb): invite affordance and tenant access boundaries |
| Jobs, gigs and internships | [`public-site`](../test/e2e/public-site.spec.mjs): Remote turns on through Turbo without a reload and excludes on-site roles; clearing restores results; guests can't see members-only listings. [`hiring`](../test/e2e/hiring.spec.mjs): a member can see a members-only listing | [`hiring`](../test/integration/hiring_test.rb), [`individual_posting`](../test/integration/individual_posting_test.rb), [`public_site`](../test/integration/public_site_test.rb): publishing, managing posts, admin review for personal posts, visibility, external and in-app application paths |
| Applications and CVs | [`hiring`](../test/e2e/hiring.spec.mjs): applicant submits a cover note and sees View your application instead of Apply; the hiring team sees one New application with the note and can drag it to Reviewing, which persists after reload | [`hiring`](../test/integration/hiring_test.rb), [`applicant_management`](../test/integration/applicant_management_test.rb): duplicate rejection, withdrawal, tenant restrictions, stages, notes, ratings, rejection messages, bulk actions and CSV export. [`private_files`](../test/integration/private_files_test.rb): upload constraints and expiring CV links |
| Network | [`community`](../test/e2e/community.spec.mjs): a one-way follow keeps contact details and endorsements restricted; following back reveals contact details and enables adding and removing an endorsement | [`network`](../test/integration/network_test.rb), [`company_following`](../test/integration/company_following_test.rb): visibility, self-follow and endorsement rules, suggestions, and company following |
| Showcase | [`community`](../test/e2e/community.spec.mjs): a pending credit stays private; confirming makes the contributor and role appear on the public project | [`showcase`](../test/integration/showcase_test.rb), [`admin_network`](../test/integration/admin_network_test.rb): project and credit creation, decline, access restrictions, visibility, slugs and admin review |
| Notifications and Slack | [`accounts`](../test/e2e/accounts.spec.mjs): Slack prompt dismissal carries over to a fresh tab; changing one email preference persists without changing another | [`notification_settings`](../test/integration/notification_settings_test.rb), [`email_unsubscribe`](../test/integration/email_unsubscribe_test.rb), [`slack_connection`](../test/integration/slack_connection_test.rb), [`slack_jobs`](../test/integration/slack_jobs_test.rb), [`slack_prompts`](../test/integration/slack_prompts_test.rb): channel availability, unsubscribe, identity linking and disconnection, posting jobs to Slack, and when to offer Slack. Delivery is also tested in [`test/jobs`](../test/jobs) and [`test/mailers`](../test/mailers) |
| Admin portal | — | [`portal_access`](../test/integration/portal_access_test.rb): members are redirected to the separate admin sign-in. [`admin_network`](../test/integration/admin_network_test.rb), [`individual_posting`](../test/integration/individual_posting_test.rb): admins can view network records and approve personal job posts |

## Open scenarios

- **Rails coverage only:** combined onboarding and validation errors; profile
  experience and skills; job posting and admin review; candidate withdrawal,
  ratings, bulk actions and CV uploads; project creation and credit decline;
  company following; Slack connect/disconnect and email unsubscribe.
- **No full-flow assertion identified here:** password recovery (the
  [mailer test](../test/mailers/account_mailer_test.rb) checks the reset link);
  following the link from the email generated by the company invite action.
- **External providers:** Rails tests simulate provider callbacks. This suite
  doesn't sign in to live Google, GitHub or Slack.

When a feature changes, record its happy path, validation, permissions, and
visibility cases, and link the tests that assert each outcome.
