import { expect, test } from "./fixtures.mjs"

test("copying a public profile link writes its URL to the clipboard", async ({ page }) => {
  await page.context().grantPermissions(["clipboard-read", "clipboard-write"])
  await page.goto("/@kwame-browser")

  await page.getByRole("button", { name: "Copy link", exact: true }).click()
  await expect(page.getByRole("button", { name: "Copied!", exact: true })).toBeVisible()
  expect(await page.evaluate(() => navigator.clipboard.readText())).toBe(page.url())
  await expect(page.getByRole("button", { name: "Copy link", exact: true })).toBeVisible()
})

test("the mobile menu opens, closes on Escape, and navigates", async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto("/")

  const menuButton = page.getByRole("button", { name: /menu/i })
  const jobsLink = page.getByRole("navigation", { name: "Primary" }).getByRole("link", { name: "Jobs & gigs" })

  await expect(menuButton).toHaveAttribute("aria-expanded", "false")
  await expect(jobsLink).toBeHidden()

  await menuButton.click()
  await expect(menuButton).toHaveAccessibleName("Close menu")
  await expect(menuButton).toHaveAttribute("aria-expanded", "true")
  await expect(jobsLink).toBeVisible()

  await page.keyboard.press("Tab")
  await expect(jobsLink).toBeVisible()
  await page.keyboard.press("Escape")
  await expect(menuButton).toHaveAccessibleName("Open menu")
  await expect(jobsLink).toBeHidden()

  await menuButton.click()
  await jobsLink.click()
  await expect(page).toHaveURL("/jobs")
  await expect(page.getByRole("heading", { name: "Jobs & gigs" })).toBeVisible()
  await expect(menuButton).toHaveAttribute("aria-expanded", "false")
})

test("the remote jobs filter submits automatically without a full reload", async ({ page }) => {
  await page.goto("/jobs")
  const originalDocument = await page.evaluate(() => performance.timeOrigin)
  const remote = page.getByRole("checkbox", { name: "Remote" })
  const remoteRole = page.getByRole("link", { name: /Remote Rails Engineer/ })
  const officeRole = page.getByRole("link", { name: /On-site Rails Engineer/ })

  await expect(remote).not.toBeChecked()
  await expect(remoteRole).toBeVisible()
  await expect(officeRole).toBeVisible()
  await expect(page.getByRole("link", { name: /Members-only Rails Engineer/ })).toHaveCount(0)
  await remote.check()
  await expect(page).toHaveURL(/[?&]remote=1(?:&|$)/)
  await expect(remote).toBeChecked()
  await expect(remoteRole).toBeVisible()
  await expect(officeRole).toHaveCount(0)
  expect(await page.evaluate(() => performance.timeOrigin)).toBe(originalDocument)

  await page.getByRole("link", { name: "Clear filters" }).click()
  await expect(page).toHaveURL("/jobs")
  await expect(remote).not.toBeChecked()
  await expect(officeRole).toBeVisible()
})
