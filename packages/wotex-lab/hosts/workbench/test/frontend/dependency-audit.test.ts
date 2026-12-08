import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { mkdtempSync, rmSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { delimiter, join } from "node:path"
import test from "node:test"

const advisory = {
  github_advisory_id: "GHSA-gcqx-w48m-w2h4",
  module_name: "deepmerge",
  findings: [{ version: "4.3.1" }],
}

const report = (advisories: object[], count = advisories.length) => ({
  advisories: Object.fromEntries(advisories.map((advisory, index) => [index, advisory])),
  metadata: { vulnerabilities: { info: 0, low: count, moderate: 0, high: 0, critical: 0 } },
})

const check = (body: object, status: number) => {
  const directory = mkdtempSync(join(tmpdir(), "wotex-dependency-audit-"))
  try {
    // Replace the registry response while running the actual audit checker.
    writeFileSync(
      join(directory, "pnpm"),
      '#!/bin/sh\nprintf \'%s\' "$WOTEX_TEST_AUDIT_REPORT"\nexit "$WOTEX_TEST_AUDIT_STATUS"\n',
      { mode: 0o700 },
    )
    return spawnSync(
      process.execPath,
      ["--experimental-strip-types", "tools/assets/dependencies.ts"],
      {
        encoding: "utf8",
        env: {
          ...process.env,
          PATH: directory + delimiter + process.env.PATH,
          WOTEX_TEST_AUDIT_REPORT: JSON.stringify(body),
          WOTEX_TEST_AUDIT_STATUS: String(status),
        },
      },
    )
  } finally {
    rmSync(directory, { recursive: true, force: true })
  }
}

test("the dependency checker accepts a clean report", () => {
  const result = check(report([]), 0)
  assert.equal(result.status, 0, result.stdout + result.stderr)
})

test("the dependency checker refuses all advisories and registry failures", () => {
  for (const [body, status] of [
    [report([advisory]), 1],
    [report([advisory]), 0],
    [report([], 1), 0],
    [{ error: { code: "REGISTRY_UNAVAILABLE" } }, 1],
    [report([]), 1],
    [report([]), 2],
  ] as const) {
    const result = check(body, status)
    assert.notEqual(result.status, 0, result.stdout + result.stderr)
  }
})
