#!/usr/bin/env bash
# السطر اللي فوق: شغّل الملف ده بـ bash

target_dir="${1:-batches}"      # أول باراميتر، ولو مفيش يبقى batches
maintainer_id="231008969"       # رقمك
CARD_NUMBER=4111-2222-3333-4444
high_value_limit=950            # 500 + (9 * 50)

# لو الفولدر مش موجود: اطبع الخطأ على stderr واخرج بفشل
if [[ ! -d "$target_dir" ]]; then
    echo "Error: directory '$target_dir' not found" >&2
    exit 1
fi

csv_files=("$target_dir"/*.csv)     # array فيها كل ملفات CSV
# لو مفيش ملفات، أول عنصر هيبقى النجمة نفسها ومش ملف حقيقي
if [[ ! -f "${csv_files[0]}" ]]; then
    echo "Error: no .csv files in '$target_dir'" >&2
    exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0
declare -A cat_tx cat_approved cat_issues    # arrays مفتاحها اسم القسم

for filepath in "${csv_files[@]}"; do        # لف على كل ملف
    # IFS=, يقسم السطر عند الفاصلة على 4 متغيرات
    while IFS=, read -r tx_id category status amount; do
        (( total_tx += 1 ))
        (( cat_tx["$category"] += 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            (( approved_volume += amount ))
            (( cat_approved["$category"] += amount ))
        elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            (( total_issues += 1 ))
            (( cat_issues["$category"] += 1 ))
        fi

        if (( amount > high_value_limit )); then    # أكبر من، مش أكبر أو يساوي
            (( high_value_tx += 1 ))
        fi
    done < "$filepath"                       # اقرا من الملف ده
done

# \$ معناها اطبع علامة الدولار نفسها
echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo
echo "## Breakdown by Category"

# ${!cat_tx[@]} = أسماء الأقسام، و :-0 يعني لو فاضي اكتب صفر
for category in "${!cat_tx[@]}"; do
    issues=${cat_issues["$category"]:-0}
    if (( issues > 0 )); then label="[REVIEW]"; else label="[CLEAR]"; fi
    echo "-$category: ${cat_tx[$category]} transactions (\$${cat_approved[$category]:-0} approved, $issues issues) $label"
done | sort                                  # ترتيب أبجدي عشان diff
