import { CoverageReport } from "monocart-coverage-reports"

export const coverageReport = new CoverageReport({
  name: "Connect browser JavaScript coverage",
  outputDir: "./coverage-e2e",
  reports: ["v8", "v8-json", "console-summary"],
  cleanCache: false,
  outputFilter: entry => entry.sourcePath.startsWith("app/javascript/"),
  all: { dir: "./app/javascript", filter: "**/*.js" },
})
