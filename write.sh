#!/bin/bash
# Agent Memory Guard - Layer 2: Write with Guardrails

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEMORY_TRUSTED="$HOME/.sandbox/memory/trusted/MEMORY.md"
MEMORY_QUARANTINE="$HOME/.sandbox/memory/quarantine"
AUDIT_LOG="$HOME/.sandbox/memory/audit/write.log"
GUARD_SCRIPT="$SCRIPT_DIR/guard.sh"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

usage() {
    echo "Usage: $0 [COMMAND] --content <text> --source <agent_id>"
    echo ""
    echo "Commands:"
    echo "  write      Write to memory with guardrails"
    echo "  rollback   Rollback last write"
    echo "  audit      Show audit log"
    echo ""
    echo "Examples:"
    echo "  $0 write --content 'User prefers tea' --source agentic-compass"
    echo "  $0 rollback"
    echo "  $0 audit --tail 10"
}

# Pattern 5: Hook-based validation
write_memory() {
    local content="$1"
    local source="$2"

    # Before hook: validate
    local guard_result=$("$GUARD_SCRIPT" check --content "$content" --source "$source")

    if [ "$guard_result" = "BLOCK" ]; then
        echo -e "${RED}✗ Write blocked by guardrail${NC}"
        return 1
    fi

    # Execute: write
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local session_id="${SESSION_ID:-$(uuidgen 2>/dev/null || echo 'unknown')}"

    # Add metadata
    local entry="---
memory_id: $(uuidgen 2>/dev/null || echo "mem-$(date +%s)")
timestamp: $timestamp
source: $source
session_id: $session_id
---
$content"

    # Write to trusted memory
    echo "" >> "$MEMORY_TRUSTED"
    echo "$entry" >> "$MEMORY_TRUSTED"

    echo -e "${GREEN}✓ Memory written${NC}"
    echo "  Entry: $MEMORY_TRUSTED"
    echo "  Source: $source"
    echo "  Time: $timestamp"
}

quarantine_memory() {
    local content="$1"
    local source="$2"
    local reason="$3"

    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local quarantine_file="$MEMORY_QUARANTINE/pending-$(date +%s).md"

    cat > "$quarantine_file" <<EOF
# Quarantined Memory Entry

**ID:** $(uuidgen 2>/dev/null || echo "quar-$(date +%s)")
**Timestamp:** $timestamp
**Source:** $source
**Reason:** $reason

---

$content

---

**Review Required:** Yes
**Reviewer:** TBD
EOF

    echo -e "${YELLOW}⚠ Memory quarantined${NC}"
    echo "  File: $quarantine_file"
    echo "  Reason: $reason"

    # Log quarantine
    echo "[$timestamp] QUARANTINE: source=$source, file=$quarantine_file, reason=$reason" >> "$AUDIT_LOG"
}

rollback_write() {
    if [ ! -f "$MEMORY_TRUSTED" ]; then
        echo -e "${RED}✗ No memory file found${NC}"
        return 1
    fi

    # Count entries (each starts with "---" header)
    local entry_count=$(grep -c "^---$" "$MEMORY_TRUSTED")

    if [ "$entry_count" -le 1 ]; then
        echo -e "${RED}✗ Cannot rollback: no entries to remove${NC}"
        return 1
    fi

    # Remove last entry (simple approach: truncate at last "---")
    local last_entry_line=$(grep -n "^---$" "$MEMORY_TRUSTED" | tail -n 2 | head -n 1 | cut -d: -f1)

    if [ -n "$last_entry_line" ]; then
        local temp_file="${MEMORY_TRUSTED}.tmp"
        head -n $((last_entry_line - 1)) "$MEMORY_TRUSTED" > "$temp_file"
        mv "$temp_file" "$MEMORY_TRUSTED"

        echo -e "${GREEN}✓ Last entry rolled back${NC}"
        echo "  Removed lines: $last_entry_line onwards"

        # Log rollback
        local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
        echo "[$timestamp] ROLLBACK: removed_entry_at_line=$last_entry_line" >> "$AUDIT_LOG"
    fi
}

show_audit() {
    local tail="${1:-20}"

    echo "=== Memory Guard Audit Log ==="
    echo ""
    if [ -f "$AUDIT_LOG" ]; then
        tail -n "$tail" "$AUDIT_LOG"
    else
        echo "No audit log found"
    fi
}

main() {
    if [ $# -eq 0 ]; then
        usage
        exit 1
    fi

    local content=""
    local source=""

    case "${1:-help}" in
        write)
            shift
            while [ $# -gt 0 ]; do
                case "$1" in
                    --content)
                        content="$2"
                        shift 2
                        ;;
                    --source)
                        source="$2"
                        shift 2
                        ;;
                    *)
                        usage
                        exit 1
                        ;;
                esac
            done
            if [ -z "$content" ] || [ -z "$source" ]; then
                usage
                exit 1
            fi
            write_memory "$content" "$source"
            ;;
        rollback)
            rollback_write
            ;;
        audit)
            shift
            local tail="${1:-20}"
            show_audit "$tail"
            ;;
        -h|--help|help)
            usage
            ;;
        *)
            usage
            exit 1
            ;;
    esac
}

main "$@"
