#!/bin/bash

set -e

TARGET_DIR="${1:-batches}"
MAINTAINER_ID="241008525"
HIGH_VALUE_LIMIT=750

if [[ ! -d "$TARGET_DIR" ]]; then
    echo "Error: Directory '$TARGET_DIR' does not exist."
    exit 1
fi

shopt -s nullglob
files=("$TARGET_DIR"/*.csv)

if [[ ${#files[@]} -eq 0 ]]; then
    echo "Error: No CSV files found in '$TARGET_DIR'."
    exit 1
fi

total=0
approved_volume=0
issues=0
high_value=0

declare -A category_count
declare -A category_approved
declare -A category_issues

for file in "${files[@]}"; do
    while IFS=',' read -r transaction_id category status amount || [[ -n "$transaction_id" ]]; do

        [[ -z "$transaction_id" ]] && continue

        total=$((total + 1))

        if [[ "$status" == "APPROVED" ]]; then
            approved_volume=$((approved_volume + amount))
            category_approved["$category"]=$(( ${category_approved["$category"]:-0} + amount ))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            issues=$((issues + 1))
            category_issues["$category"]=$(( ${category_issues["$category"]:-0} + 1 ))
        fi

        if (( amount > HIGH_VALUE_LIMIT )); then
            high_value=$((high_value + 1))
        fi

        category_count["$category"]=$(( ${category_count["$category"]:-0} + 1 ))

    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value"
echo
echo "## Breakdown by Category"

for category in $(printf '%s\n' "${!category_count[@]}" | sort); do
    count=${category_count["$category"]}
    approved=${category_approved["$category"]:-0}
    category_issue=${category_issues["$category"]:-0}

    if (( category_issue > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    echo "-$category: $count transactions (\$$approved approved, $category_issue issues) [$label]"
done
