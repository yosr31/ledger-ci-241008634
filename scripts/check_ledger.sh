#!/usr/bin/env bash

failures=0

check_structure() {
  local d
  for d in batches scripts tests/sample_batches; do
    if [[ -d "$d" ]]; then
      echo "[PASS] directory $d exists"
    else
      echo "[FAIL] directory $d is missing"
      failures=$((failures + 1))
    fi
  done
  if [[ -f tests/expected_output.txt ]]; then
    echo "[PASS] tests/expected_output.txt exists"
  else
    echo "[FAIL] tests/expected_output.txt is missing"
    failures=$((failures + 1))
  fi
}

check_scripts() {
  local script first_line
  for script in scripts/*.sh; do
    first_line=$(head -n 1 "$script")
    if [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]]; then
      echo "[PASS] $script has valid shebang"
    else
      echo "[FAIL] $script has invalid shebang"
      failures=$((failures + 1))
    fi
    if [[ -x "$script" ]]; then
      echo "[PASS] $script is executable"
    else
      echo "[FAIL] $script is not executable"
      failures=$((failures + 1))
    fi
    if bash -n "$script"; then
      echo "[PASS] $script syntax OK"
    else
      echo "[FAIL] $script has syntax errors"
      failures=$((failures + 1))
    fi
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/; then
    echo "[FAIL] possible secret found"
    failures=$((failures + 1))
  else
    echo "[PASS] no secrets found"
  fi
}

check_batches() {
  local file tx_id category status amount extra
  for file in batches/*.csv; do
    if [[ ! -s "$file" ]]; then
      echo "[FAIL] $file is empty"
      failures=$((failures + 1))
      continue
    fi
    while IFS=, read -r tx_id category status amount extra; do
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "[FAIL] $file: bad columns in row: $tx_id,$category,$status,$amount"
        failures=$((failures + 1))
      elif [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] $file: invalid status '$status' in $tx_id"
        failures=$((failures + 1))
      elif [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] $file: invalid amount '$amount' in $tx_id"
        failures=$((failures + 1))
      fi
    done < "$file"
  done
  echo "[INFO] batch validation finished"
}

check_functional_test() {
  if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "[PASS] functional test matches expected output"
  else
    echo "[FAIL] functional test output differs"
    failures=$((failures + 1))
  fi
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



