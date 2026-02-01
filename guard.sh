#!/bin/bash
# Agent Memory Guard - Layer 1: Guard Before Write

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MEMORY_TRUSTED="$HOME/.sandbox/memory/trusted/MEMORY.md"
MEMORY_QUARANTINE="$HOME/.sandbox/memory/quarantine"
AUDIT_LOG="$HOME/.sandbox/memory/audit/write.log"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Risk levels (from agent-guardrails pattern)
declare -A RISK_ACTIONS
RISK_ACTIONS[LOW]="immediate"
RISK_ACTIONS[MEDIUM]="short_delay"
RISK_ACTIONS[HIGH]="human_review"
RISK_ACTIONS[CRITICAL]="manual_approval"

usage() {
    echo "Usage: $0 [COMMAND] --content <text> --source <agent_id>"
    echo ""
    echo "Commands:"
    echo "  check      Check if memory write should be allowed"
    echo "  validate   Full validation with reason"
    echo "  init       Initialize memory guard structure"
    echo ""
    echo "Examples:"
    echo "  $0 check --content 'User prefers tea' --source agentic-compass"
    echo "  $0 init"
}

log_audit() {
    local event="$1"
    local details="$2"
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local session_id="${SESSION_ID:-$(uuidgen 2>/dev/null || echo 'unknown')}"

    echo "[$timestamp] [$session_id] $event: $details" >> "$AUDIT_LOG"
}

init_memory_guard() {
    echo "🔧 Initializing Agent Memory Guard..."

    # Create directories
    mkdir -p "$(dirname "$MEMORY_TRUSTED")"
    mkdir -p "$MEMORY_QUARANTINE"
    mkdir -p "$(dirname "$AUDIT_LOG")"

    # Initialize trusted memory
    if [ ! -f "$MEMORY_TRUSTED" ]; then
        echo "# MEMORY.md - Trusted Agent Memory" > "$MEMORY_TRUSTED"
        echo "" >> "$MEMORY_TRUSTED"
        echo "---" >> "$MEMORY_TRUSTED"
        echo "Guarded by: agent-memory-guard" >> "$MEMORY_TRUSTED"
        echo "Initialized: $(date -u +"%Y-%m-%dT%H:%M:%SZ")" >> "$MEMORY_TRUSTED"
    fi

    # Initialize audit log
    if [ ! -f "$AUDIT_LOG" ]; then
        echo "# Agent Memory Guard - Audit Log" > "$AUDIT_LOG"
        echo "" >> "$AUDIT_LOG"
    fi

    echo -e "${GREEN}✓ Memory guard initialized${NC}"
    echo "  Trusted memory: $MEMORY_TRUSTED"
    echo "  Quarantine: $MEMORY_QUARANTINE"
    echo "  Audit log: $AUDIT_LOG"
}

# Pattern 2: Multi-criteria scoring
assess_source_risk() {
    local source="$1"

    # Trusted internal sources
    case "$source" in
        "agentic-compass"|"agent-observability"|"agent-learning-loop")
            echo "0"
            ;;
        "internal")
            echo "1"
            ;;
        "user_input")
            echo "2"
            ;;
        "external_api"|"moltbook"|"web_search")
            echo "3"
            ;;
        *)
            echo "4"
            ;;
    esac
}

check_patterns() {
    local content="$1"

    # Check for contradiction patterns
    local contradictions=("not " "never " "opposite" "contradicts" "wrong" "incorrect")
    local risk=0

    for pattern in "${contradictions[@]}"; do
        if echo "$content" | grep -qi "$pattern"; then
            ((risk++))
        fi
    done

    echo "$risk"
}

check_confidence_keywords() {
    local content="$1"

    # Look for confidence indicators
    local high_conf=("definitely" "certainly" "always" "never" "must")
    local low_conf=("maybe" "might" "possibly" "suggests" "appears")

    local high_count=0
    local low_count=0

    for word in "${high_conf[@]}"; do
        if echo "$content" | grep -qi "\b$word\b"; then
            ((high_count++))
        fi
    done

    for word in "${low_conf[@]}"; do
        if echo "$content" | grep -qi "\b$word\b"; then
            ((low_count++))
        fi
    done

    # More low confidence = higher risk
    local risk=$((low_count - high_count))
    if [ "$risk" -lt 0 ]; then
        echo "0"
    elif [ "$risk" -gt 3 ]; then
        echo "3"
    else
        echo "$risk"
    fi
}

# Pattern 2: Multi-criteria scoring (aggregated)
assess_memory_risk() {
    local content="$1"
    local source="$2"

    local source_risk=$(assess_source_risk "$source")
    local pattern_risk=$(check_patterns "$content")
    local confidence_risk=$(check_confidence_keywords "$content")

    # Aggregate (0-10 scale)
    local total_risk=$((source_risk + pattern_risk + confidence_risk))

    echo "$total_risk"
}

# Pattern 1: Risk-based decision
decide_action() {
    local risk="$1"

    if [ "$risk" -ge 7 ]; then
        echo "CRITICAL"
    elif [ "$risk" -ge 5 ]; then
        echo "HIGH"
    elif [ "$risk" -ge 3 ]; then
        echo "MEDIUM"
    else
        echo "LOW"
    fi
}

validate_write() {
    local content="$1"
    local source="$2"

    local risk=$(assess_memory_risk "$content" "$source")
    local action=$(decide_action "$risk")
    local quarantine="${RISK_ACTIONS[$action]}"

    echo "=== Memory Guard Validation ==="
    echo "Source: $source"
    echo "Risk Level: $action (score: $risk/10)"
    echo "Action: $quarantine"

    if [ "$quarantine" = "manual_approval" ]; then
        log_audit "BLOCKED" "source=$source, risk=$risk, action=manual_approval"
        echo -e "${RED}✗ Blocked: Manual approval required${NC}"
        return 1
    elif [ "$quarantine" = "human_review" ]; then
        log_audit "QUARANTINE" "source=$source, risk=$risk, action=human_review"
        echo -e "${YELLOW}⚠ Quarantined: Human review required${NC}"
        return 0
    elif [ "$quarantine" = "short_delay" ]; then
        log_audit "DELAYED" "source=$source, risk=$risk, action=short_delay"
        echo -e "${YELLOW}⏳ Delayed: Short wait (5 min)${NC}"
        return 0
    else
        log_audit "ALLOWED" "source=$source, risk=$risk, action=immediate"
        echo -e "${GREEN}✓ Allowed: Immediate write${NC}"
        return 0
    fi
}

check_write() {
    local content="$1"
    local source="$2"

    local risk=$(assess_memory_risk "$content" "$source")
    local action=$(decide_action "$risk")
    local quarantine="${RISK_ACTIONS[$action]}"

    if [ "$quarantine" = "manual_approval" ]; then
        echo "BLOCK"
    else
        echo "ALLOW"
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
        init)
            init_memory_guard
            ;;
        validate)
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
            validate_write "$content" "$source"
            ;;
        check)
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
            check_write "$content" "$source"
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
