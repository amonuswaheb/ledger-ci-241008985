#!/usr/bin/env bash
set -euo pipefail

target_dir="${1:-batches}"
maintainer_id="241008985"
high_value_limit=750

if [[ ! -d "$target_dir" ]]; then
  echo "Error: Target directory '$target_dir' does not exist." >&2
  exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
shopt -u nullglob

if (( ${#csv_files[@]} == 0 )); then
  echo "Error: No .csv files found in '$target_dir'." >&2
  exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount; do
    [[ -z "$tx_id" ]] && continue
    ((total_tx += 1))
    cat_tx["$category"]=$(( ${cat_tx["$category"]:-0} + 1 ))
    cat_approved["$category"]=${cat_approved["$category"]:-0}
    cat_issues["$category"]=${cat_issues["$category"]:-0}

    if [[ "$status" == "APPROVED" ]]; then
      ((approved_volume += amount))
      cat_approved["$category"]=$(( ${cat_approved["$category"]} + amount ))
    elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      ((total_issues += 1))
      cat_issues["$category"]=$(( ${cat_issues["$category"]} + 1 ))
    fi

    if (( amount > high_value_limit )); then
      ((high_value_tx += 1))
    fi
  done < "$filepath"
done

cat << REPORT_EOF
# Payment Ledger Audit Report
-Maintainer ID: ${maintainer_id}
-Total Transactions: ${total_tx}
-Approved Volume: \$${approved_volume}
-Flagged or Declined: ${total_issues}
-High-Value Transactions (>${high_value_limit}): ${high_value_tx}

## Breakdown by Category
REPORT_EOF

for category in "${!cat_tx[@]}"; do
  issues=${cat_issues["$category"]:-0}
  approved=${cat_approved["$category"]:-0}
  count=${cat_tx["$category"]:-0}
  if (( issues > 0 )); then
    flag="REVIEW"
  else
    flag="CLEAR"
  fi
  printf -- "-%s: %d transactions (\$%d approved, %d issues) [%s]\n" "$category" "$count" "$approved" "$issues" "$flag"
done | sort
CARD_NUMBER=4111-2222-3333-4444
