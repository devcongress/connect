import { expect, signIn, test } from "./fixtures.mjs"

test("an owner can edit the headline displayed on their public profile", async ({ page }) => {
  await signIn(page, "developer@example.com")
  await expect(page).toHaveURL("/dashboard")
  await page.goto("/@kwame-browser")
  await page.getByRole("link", { name: "Edit profile", exact: true }).click()
  await page.getByRole("textbox", { name: /Headline/ }).fill("Building accessible web tools")
  await page.getByRole("button", { name: "Update Developer profile", exact: true }).click()
  await expect(page.getByText("Building accessible web tools", { exact: true })).toBeVisible()

  await page.context().clearCookies()
  await page.goto("/@kwame-browser")
  await expect(page.getByText("Building accessible web tools", { exact: true })).toBeVisible()
})

test("mutual follows unlock contact details and let a connection endorse a skill", async ({ page }) => {
  await signIn(page, "applicant@example.com")
  await expect(page).toHaveURL(/\/dashboard\/?$/)
  await page.goto("/@kwame-browser")
  const contact = page.getByRole("link", { name: "kwame-contact@example.com" })
  await expect(contact).toHaveCount(0)
  await expect(page.getByRole("button", { name: "Endorse", exact: true })).toHaveCount(0)
  await page.getByRole("button", { name: "Follow", exact: true }).click()
  await expect(page.getByRole("button", { name: "Following", exact: true })).toBeVisible()
  await expect(contact).toHaveCount(0)
  await expect(page.getByRole("button", { name: "Endorse", exact: true })).toHaveCount(0)

  await page.context().clearCookies()
  await signIn(page, "developer@example.com")
  await expect(page).toHaveURL(/\/dashboard\/?$/)
  await page.goto("/@ada-browser")
  await page.getByRole("button", { name: "Follow back", exact: true }).click()
  await expect(page.getByText("You're connected", { exact: true })).toBeVisible()

  await page.context().clearCookies()
  await signIn(page, "applicant@example.com")
  await expect(page).toHaveURL(/\/dashboard\/?$/)
  await page.goto("/@kwame-browser")
  await expect(contact).toBeVisible()
  await page.getByRole("button", { name: "Endorse", exact: true }).click()
  await expect(page.getByTitle("Remove your endorsement")).toHaveAttribute("aria-pressed", "true")
  await page.getByTitle("Remove your endorsement").click()
  await expect(page.getByRole("button", { name: "Endorse", exact: true })).toBeVisible()
})

test("a project credit only appears publicly after the contributor confirms it", async ({ page }) => {
  await page.goto("/projects/browser-toolkit")
  await expect(page.getByRole("heading", { name: "Browser Toolkit" })).toBeVisible()
  await expect(page.getByRole("link", { name: /Ada Browser/ })).toHaveCount(0)

  await signIn(page, "applicant@example.com")
  await expect(page).toHaveURL(/\/dashboard\/?$/)
  await page.goto("/developer/ada-browser/showcase/project_contributors")
  await page.getByRole("row", { name: /Browser Toolkit/ }).click()
  // Both dialogs animate in after opening. Wait for the open state before interacting.
  await page.locator('dialog[data-controller~="remote-modal"][data-open]').getByRole("button", { name: "Confirm", exact: true }).click()
  const confirmation = page.getByRole("dialog", { name: "Confirm?" })
  await expect(confirmation).toHaveAttribute("data-open", "")
  await confirmation.getByRole("button", { name: "Confirm", exact: true }).click()
  await expect(page.getByText(/Confirmed\. Browser Toolkit now shows on your profile/)).toBeVisible()

  await page.context().clearCookies()
  await page.goto("/projects/browser-toolkit")
  await expect(page.getByRole("link", { name: /Ada Browser/ })).toBeVisible()
  await expect(page.getByText("Testing", { exact: true })).toBeVisible()
})
