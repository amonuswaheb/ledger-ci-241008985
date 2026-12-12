#!/usr/bin/env bash
set -u
failures=0

fail_check() {
  echo "[FAIL] $1" >&2
  ((failures += 1))
}

check_structure() {
  for dir in "batches" "scripts" "tests/sample_batches"; do
    [[ -d "$dir" ]] || fail_check "Missing required directory: $dir"
  done
  [[ -f "tests/expected_output.txt" ]] || fail_check "Missing required file: tests/expected_output.txt"
}

check_scripts() {
  local script first_line
  for script in scripts/*.sh; do
    [[ -e "$script" ]] || continue
    first_line=$(head -n 1 "$script" || true)
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      fail_check "Invalid shebang in $script: $first_line"
    fi
    [[ -x "$script" ]] || fail_check "Script is not executable: $script"
    bash -n "$script" || fail_check "Syntax error in script: $script"
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" "(CARD_NUMBER=|CVV=|SECRET_KEY=)" batches/ scripts/; then
    fail_check "Potential hardcoded secret detected in batches/ or scripts/"
  fi
}

check_batches() {
  local csv_file tx_id category status amount extra
  for csv_file in batches/*.csv; do
    [[ -e "$csv_file" ]] || continue
    [[ -s "$csv_file" ]] || { fail_check "CSV file is empty: $csv_file"; continue; }
    while IFS=, read -r tx_id category status amount extra; do
      [[ -z "$tx_id" && -z "$category" && -z "$status" && -z "$amount" && -z "${extra:-}" ]] && continue
      if [[ -z "$tx_id" || -z "$category" || -n "${extra:-}" ]]; then
        fail_check "Invalid column count in $csv_file: $tx_id,$category,$status,$amount"
        continue
      fi
      [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail_check "Invalid status '$status' in $csv_file for $tx_id"
      [[ "$amount" =~ ^[0-9]+$ ]] || fail_check "Invalid amount '$amount' in $csv_file for $tx_id"
    done < "$csv_file"
  done
}

check_functional_test() {
  diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt || fail_check "Functional test diff failed against tests/expected_output.txt"
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
