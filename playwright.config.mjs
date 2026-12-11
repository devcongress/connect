import { defineConfig } from "@playwright/test"

const baseURL = "http://127.0.0.1:3100"

export default defineConfig({
  testDir: "./test/e2e",
  forbidOnly: Boolean(process.env.CI),
  use: {
    baseURL,
    browserName: "chromium",
    trace: "retain-on-failure",
  },
  webServer: {
    command: "yarn build && yarn build:css && bin/rails db:prepare && bin/rails server --binding 127.0.0.1 --port 3100",
    env: { RAILS_ENV: "test", COVERAGE: "0" },
    url: `${baseURL}/up`,
    timeout: 120_000,
    reuseExistingServer: false,
  },
})
