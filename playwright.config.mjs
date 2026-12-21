import { defineConfig } from "@playwright/test"

const baseURL = "http://127.0.0.1:3100"

export default defineConfig({
  testDir: "./test/e2e",
  forbidOnly: Boolean(process.env.CI),
  globalSetup: process.env.PLAYWRIGHT_COVERAGE === "1" ? "./test/e2e/coverage-setup.mjs" : undefined,
  use: {
    baseURL,
    browserName: "chromium",
    trace: "retain-on-failure",
  },
  webServer: {
    command: "yarn build && yarn build:css && sh test/e2e/server.sh",
    gracefulShutdown: { signal: "SIGTERM", timeout: 5000 },
    url: `${baseURL}/up`,
    timeout: 120_000,
    reuseExistingServer: false,
  },
})
