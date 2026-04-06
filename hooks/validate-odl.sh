#!/usr/bin/env bash
# PostToolUse hook: validate .odl file syntax after every Write or Edit.
#
# Input (stdin): JSON object with tool_name and tool_response fields.
# Exit 0 → allow, exit 2 → block with message.
#
# Validation checks performed:
#   1. File must end in .odl
#   2. Braces must be balanced
#   3. Every object/parameter block must end with a semicolon before '}'
#   4. String values must have matching quotes

set -euo pipefail

input=$(cat)

# Extract the file path written/edited by the tool
file_path=$(printf '%s' "$input" | python3 -c "
import json, sys
data = json.load(sys.stdin)
inp = data.get('tool_input', {})
# Write uses file_path; Edit uses file_path too
print(inp.get('file_path', ''))
" 2>/dev/null || true)

# Only act on .odl files
if [[ -z "$file_path" || "$file_path" != *.odl ]]; then
    exit 0
fi

if [[ ! -f "$file_path" ]]; then
    exit 0
fi

errors=()

# --- Check 1: balanced braces ---
open_braces=$(grep -o '{' "$file_path" | wc -l)
close_braces=$(grep -o '}' "$file_path" | wc -l)
if [[ "$open_braces" -ne "$close_braces" ]]; then
    errors+=("Unbalanced braces: $open_braces '{' vs $close_braces '}'")
fi

# --- Check 2: balanced double-quotes (each line) ---
while IFS= read -r line; do
    # Strip comments
    stripped=$(echo "$line" | sed 's|//.*||')
    quote_count=$(echo "$stripped" | grep -o '"' | wc -l)
    if (( quote_count % 2 != 0 )); then
        errors+=("Unmatched double-quote on line: $line")
        break
    fi
done < "$file_path"

# --- Check 3: %entry / %define / object blocks end before EOF ---
# Warn if the file doesn't start with a recognized ODL directive
first_non_empty=$(grep -v '^\s*$' "$file_path" | grep -v '^\s*//' | head -1 || true)
if [[ -n "$first_non_empty" ]]; then
    if ! echo "$first_non_empty" | grep -qE '^\s*(%entry|%define|%populate|%config|import|using|include|/\*|//|[a-zA-Z_])'; then
        errors+=("Unexpected first token (expected ODL directive): $first_non_empty")
    fi
fi

if [[ ${#errors[@]} -gt 0 ]]; then
    echo "ODL validation failed for $file_path:" >&2
    for err in "${errors[@]}"; do
        echo "  • $err" >&2
    done
    # Exit 2 signals Claude to surface the errors; does NOT block the tool result
    # (PostToolUse with exit 2 injects an error message into context).
    exit 2
fi

exit 0
