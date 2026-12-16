#!/usr/bin/env bash
failures=0      # عداد عام للأخطاء

# دالة صغيرة: تطبع الخطأ وتزود العداد
fail() {
    echo "[FAIL] $1" >&2
    (( failures += 1 ))
}

# 1) الفولدرات والملفات الأساسية موجودة؟
check_structure() {
    local dir
    for dir in batches scripts tests/sample_batches; do
        [[ -d "$dir" ]] || fail "Missing directory: $dir"      # || = لو لأ
    done
    [[ -f tests/expected_output.txt ]] || fail "Missing tests/expected_output.txt"
}

# 2) كل سكريبت: أول سطر صح، قابل للتشغيل، ومفيهوش syntax error
check_scripts() {
    local script first_line
    for script in scripts/*.sh; do
        first_line=$(head -n 1 "$script")
        [[ "$first_line" == "#!/usr/bin/env bash" || "$first_line" == "#!/bin/bash" ]] || fail "Bad shebang: $script"
        [[ -x "$script" ]] || fail "Not executable: $script"
        bash -n "$script" || fail "Syntax error: $script"      # -n = افحص من غير تشغيل
    done
}

# 3) أسرار مسربة؟ grep بينجح لما يلاقي، فالنجاح هنا معناه فشل
check_secrets() {
    # -r فولدرات، -n رقم السطر، -E أكتر من نمط. بنستثني الملف ده عشان فيه الكلمات نفسها
    if grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/; then
        fail "Secret found in batches/ or scripts/"
    fi
}

# 4) شكل كل سطر في الـ CSV
check_batches() {
    local file tx_id category status amount extra
    for file in batches/*.csv; do
        if [[ ! -s "$file" ]]; then      # -s = موجود ومش فاضي
            fail "Empty or missing: $file"
            continue
        fi
        # extra بياخد أي عمود زيادة، والشرط الأخير عشان آخر سطر من غير newline
        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id" ]]; do
            [[ -n "$tx_id" && -n "$category" && -z "$extra" ]] || fail "$file: bad columns ($tx_id)"
            [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]] || fail "$file: bad status ($tx_id)"
            [[ "$amount" =~ ^[0-9]+$ ]] || fail "$file: bad amount ($tx_id)"
        done < "$file"
    done
}

# 5) ناتج التقرير مطابق للمتوقع؟
check_functional_test() {
    diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt || fail "Report does not match expected output"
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
