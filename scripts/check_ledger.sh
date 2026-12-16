#!/usr/bin/env bash
failures=0

fail() {
  echo "[FAIL] $1"
  failures=$((failures + 1))
}

check_structure() {
  local dir
  for dir in batches scripts tests/sample_batches; do
    [[ -d "$dir" ]] || fail "Missing directory: $dir"
  done
  [[ -f tests/expected_output.txt ]] || fail "Missing tests/expected_output.txt"
}

check_scripts() {
  local script first
  for script in scripts/*.sh; do
    first=$(head -n 1 "$script")
    [[ "$first" == "#!/usr/bin/env bash" || "$first" == "#!/bin/bash" ]] || fail "Bad shebang: $script"
    [[ -x "$script" ]] || fail "Not executable: $script"
    bash -n "$script" || fail "Syntax error: $script"
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
    fail "Secret pattern found"
  fi
}

check_batches() {
  local file tx_id category status amount extra
  for file in batches/*.csv; do
    if [[ ! -s "$file" ]]; then
      fail "Empty or missing: $file"
      continue
    fi
    while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id" ]]; do
      [[ -n "$tx_id" && -n "$category" && -z "$extra" ]] || fail "Bad columns in $file: $tx_id"
      [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail "Bad status in $file: $tx_id ($status)"
      [[ "$amount" =~ ^[0-9]+$ ]] || fail "Bad amount in $file: $tx_id ($amount)"
    done < "$file"
  done
}

check_functional_test() {
  diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt || fail "Report differs from expected output"
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
fi
echo "RESULT: $failures CHECK(S) FAILED!" >&2
exit 1
