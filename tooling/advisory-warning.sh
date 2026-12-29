#!/usr/bin/env bash
# Turns the findings of a failed dependency audit into one GitHub warning.
#
#   tooling/advisory-warning.sh AUDIT LOG
#
# An advisory in an external library is outside this repository's control, so
# CI reports it without failing. LOG is the output of the failed AUDIT. The
# script fails when LOG holds no finding: the audit itself did not work, and
# that must not pass as a warning.
set -euo pipefail

if [ "$#" -ne 2 ]; then echo "usage: $0 AUDIT LOG" >&2; exit 2; fi
audit=$1
log=$2

case "$audit" in
  mix_audit | deps_audit) finding='Vulnerabilities found!' ;;
  hex_audit) finding='Found (retired packages|packages with security advisories)' ;;
  cargo_audit) finding='[0-9]+ (vulnerability|vulnerabilities|denied warnings?) found' ;;
  pip_audit) finding='Found [0-9]+ known vulnerabilit(y|ies)' ;;
  native_audit) finding=': [1-9][0-9]* advisories ' ;;
  *) echo "unknown audit: $audit" >&2; exit 2 ;;
esac

if ! grep -qE "$finding" "$log"; then
  echo "$audit failed without reporting a finding" >&2
  exit 1
fi

identifier='(CVE-[0-9]{4}-[0-9]+|GHSA(-[0-9a-z]{4}){3}|(RUSTSEC|PYSEC|OSV)-[0-9]{4}-[0-9]+)'
ids=$(grep -oE "$identifier" "$log" | sort -u | paste -sd ' ' - || true)
echo "::warning title=Dependency advisory::$audit: ${ids:-no identifier}. The log of this step has the details."
