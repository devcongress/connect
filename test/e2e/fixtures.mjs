import { readFile } from "node:fs/promises"
import { test as base } from "@playwright/test"

const bundle = new URL("../../app/assets/builds/application.js", import.meta.url)

export const test = base.extend({
  page: async ({ page }, use) => {
    if (process.env.PLAYWRIGHT_COVERAGE !== "1") {
      await use(page)
      return
    }

    const { coverageReport } = await import("./coverage-report.mjs")
    await page.coverage.startJSCoverage({ resetOnNavigation: false })
    try {
      await use(page)
    } finally {
      const entries = (await page.coverage.stopJSCoverage()).filter(entry =>
        /^\/assets\/application(?:-[\da-f]+)?\.js$/.test(new URL(entry.url).pathname)
      )
      if (entries.length > 0) {
        const mapFile = new URL("application.js.map", bundle)
        const sourceMap = JSON.parse(await readFile(mapFile, "utf8"))
        // esbuild emits paths relative to the map; Monocart needs the resolved URLs.
        sourceMap.sources = sourceMap.sources.map(source => new URL(source, mapFile).href)
        await coverageReport.add(entries.map(entry => ({ ...entry, url: bundle.href, sourceMap })))
      }
    }
  },
})

export { expect } from "@playwright/test"

export async function signIn(page, email, password = "password123") {
  await page.goto("/users/login")
  await page.getByLabel("Email").fill(email)
  await page.getByLabel("Password", { exact: true }).fill(password)
  await page.getByRole("button", { name: "Login", exact: true }).click()
}
