import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"

const audit = spawnSync("pnpm", ["audit", "--json"], { encoding: "utf8" })
assert.ok(!audit.error && (audit.status === 0 || audit.status === 1), audit.stderr)
const report = JSON.parse(audit.stdout)
assert.ok(report.advisories && report.metadata?.vulnerabilities && !report.error)
console.log(audit.stdout)
const advisories = Object.values(report.advisories)
const total = Object.values(report.metadata.vulnerabilities).reduce((sum: number, count) => {
  assert.ok(Number.isInteger(count) && Number(count) >= 0)
  return sum + Number(count)
}, 0)
assert.equal(total, advisories.length, "registry audit counts do not match its findings")
assert.equal(advisories.length, 0, "unremediated dependency advisories")
assert.equal(audit.status, 0, "registry audit failed without findings")
