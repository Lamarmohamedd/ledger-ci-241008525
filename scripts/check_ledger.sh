#!/bin/bash

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

FAILURES=0

pass() {
    echo "[PASS] $1"
}

fail() {
    echo "[FAIL] $1"
    FAILURES=$((FAILURES + 1))
}

echo "=================================="
echo " PAYMENT LEDGER VALIDATION"
echo "=================================="

# PHASE 1: Structure validation
echo
echo "PHASE 1: Project Structure"

required_files=(
    ".gitignore"
    ".github/workflows/ci.yml"
    "batches/batch1.csv"
    "batches/batch2.csv"
    "scripts/generate_ledger.sh"
    "scripts/check_ledger.sh"
    "tests/sample_batches/sample.csv"
    "tests/expected_output.txt"
)

for file in "${required_files[@]}"; do
    if [[ -f "$file" ]]; then
        pass "Found $file"
    else
        fail "Missing $file"
    fi
done

# PHASE 2: Script validation
echo
echo "PHASE 2: Script Validation"

for script in scripts/generate_ledger.sh scripts/check_ledger.sh; do
    if [[ -x "$script" ]]; then
        pass "$script is executable"
    else
        fail "$script is not executable"
    fi

    if head -n 1 "$script" | grep -q '^#!/bin/bash'; then
        pass "$script has a Bash shebang"
    else
        fail "$script has an incorrect shebang"
    fi

    if bash -n "$script"; then
        pass "$script syntax is valid"
    else
        fail "$script has syntax errors"
    fi
done

# PHASE 3: Secret scanning
echo
echo "PHASE 3: Secret Scanning"

if grep -RInE 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches scripts \
    --exclude=check_ledger.sh; then
    fail "Potential secret detected"
else
    pass "No prohibited secret patterns found"
fi

# PHASE 4: CSV validation
echo
echo "PHASE 4: CSV Validation"

csv_files=(batches/*.csv tests/sample_batches/*.csv)

for file in "${csv_files[@]}"; do
    if [[ ! -f "$file" ]]; then
        fail "Missing CSV file: $file"
        continue
    fi

    if awk -F',' '
        NF != 4 { exit 1 }
        $1 == "" || $2 == "" { exit 1 }
        $3 != "APPROVED" && $3 != "DECLINED" && $3 != "FLAGGED" { exit 1 }
        $4 !~ /^[0-9]+$/ { exit 1 }
        END {
            if (NR == 0) exit 1
        }
    ' "$file"; then
        pass "$file has valid CSV records"
    else
        fail "$file contains invalid CSV records"
    fi
done

# PHASE 5: Functional testing
echo
echo "PHASE 5: Functional Testing"

if diff -u tests/expected_output.txt <(bash scripts/generate_ledger.sh tests/sample_batches); then
    pass "Generated report matches expected output"
else
    fail "Generated report does not match expected output"
fi

# FINAL RESULT
echo
echo "=================================="

if (( FAILURES == 0 )); then
    echo "ALL CHECKS PASSED!"
    exit 0
else
    echo "VALIDATION FAILED: $FAILURES issue(s)"
    exit 1
fi
