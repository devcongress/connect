import { coverageReport } from "./coverage-report.mjs"

export default function setupCoverage() {
  coverageReport.cleanCache()

  return async () => {
    const result = await coverageReport.generate()
    if (!result?.files.some(file => file.summary.bytes.covered > 0)) {
      throw new Error("No application JavaScript coverage was collected")
    }
  }
}
