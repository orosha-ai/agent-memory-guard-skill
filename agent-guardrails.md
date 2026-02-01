# Agent Guardrails - Reusable Patterns
**Extracted from shipped skills**

**Created:** 2026-02-01 07:35 UTC
**Source:** Agentic Learning Loop, Secure Agent Sandbox

---

## Purpose

Capture reusable guardrail patterns to avoid reinventing logic in future skills.

---

## Pattern 1: Risk-Based Decision Matrix

### From: `Secure Agent Sandbox/prompt_filter.sh`

**Concept:** Map detected risks to discrete actions

```bash
# Risk levels and corresponding actions
declare -A RISK_ACTIONS
RISK_ACTIONS[LOW]="LOG"
RISK_ACTIONS[MEDIUM]="APPROVE"
RISK_ACTIONS[HIGH]="BLOCK"
RISK_ACTIONS[CRITICAL]="TERMINATE"

# Decision function
decide_action() {
    local risk_level="$1"
    local action="${RISK_ACTIONS[$risk_level]}"
    echo "$action"
}
```

**Reusable for:**
- Memory validation (allow vs quarantine)
- Tool permissions (allow vs deny)
- External API calls (proceed vs block)

**Pattern:**
```
Detect Risk → Map to Action → Execute → Log
```

---

## Pattern 2: Multi-Criteria Scoring

### From: `Secure Agent Sandbox/prompt_filter.sh`

**Concept:** Check multiple risk dimensions, aggregate score

```bash
# Check multiple dimensions
credential_risk=$(check_credential_extraction "$prompt")
file_access_risk=$(check_file_access "$prompt")
instruction_override_risk=$(check_instruction_override "$prompt")
code_execution_risk=$(check_code_execution "$prompt")

# Aggregate
total_risk=0
[ "$credential_risk" = "HIGH" ] && ((total_risk+=3))
[ "$file_access_risk" = "MEDIUM" ] && ((total_risk+=2))
[ "$instruction_override_risk" = "LOW" ] && ((total_risk+=1))
[ "$code_execution_risk" = "CRITICAL" ] && ((total_risk+=5))

# Final decision
if [ $total_risk -ge 5 ]; then
    echo "BLOCK"
elif [ $total_risk -ge 3 ]; then
    echo "APPROVE"
else
    echo "LOG"
fi
```

**Reusable for:**
- Memory trust scoring (source + content + timing)
- Skill safety assessment (permissions + code + reputation)
- Agent behavior drift (metrics + decisions + logs)

---

## Pattern 3: Audit Logging

### From: `Agentic Learning Loop/learn.sh` + `Secure Agent Sandbox/credentials.sh`

**Concept:** Structured logging with timestamps + context

```bash
# Simple audit log
log_audit() {
    local event_type="$1"
    local details="$2"
    local timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    local agent_id="${AGENT_ID:-unknown}"
    local session_id="${SESSION_ID:-$(uuidgen)}"

    # JSON-structured
    echo "{
        \"timestamp\": \"$timestamp\",
        \"event\": \"$event_type\",
        \"agent_id\": \"$agent_id\",
        \"session_id\": \"$session_id\",
        \"details\": $details
    }" >> "$AUDIT_LOG"
}

# Usage
log_audit "memory_write" '{
    "source": "agentic-compass",
    "confidence": 0.85,
    "quarantine": false
}'
```

**Reusable for:**
- All skill-level operations
- Memory writes (who, when, why)
- Security events (attacks, blocks, approvals)

---

## Pattern 4: State Persistence (JSON)

### From: `Agentic Learning Loop/metrics.json`

**Concept:** Simple JSON file for state storage

```bash
# Initialize
init_db() {
    echo '{}' > "$DB_FILE"
}

# Read
read_db() {
    cat "$DB_FILE"
}

# Write (atomic)
write_db() {
    local data="$1"
    local temp_file="${DB_FILE}.tmp"
    echo "$data" > "$temp_file"
    mv "$temp_file" "$DB_FILE"
}

# Update field
update_field() {
    local key="$1"
    local value="$2"
    local data=$(read_db)
    local updated=$(echo "$data" | jq ".$key = $value")
    write_db "$updated"
}
```

**Reusable for:**
- Metrics storage
- Confidence scores
- Quarantine queue
- Reputation scores

---

## Pattern 5: Hook-Based Validation

### From: `Secure Agent Sandbox/sandbox.sh` (before/after hooks)

**Concept:** Pre-check, execute, post-audit

```bash
# Before hook (validation)
validate_before() {
    local operation="$1"
    local payload="$2"

    # 1. Risk assessment
    local risk=$(assess_risk "$payload")
    if [ "$risk" = "CRITICAL" ]; then
        log_error "Blocked: $operation (risk: $risk)"
        return 1
    fi

    # 2. Permission check
    if ! check_permissions "$operation"; then
        log_error "Blocked: $operation (permission denied)"
        return 1
    fi

    return 0
}

# Execute operation
execute_operation() {
    local operation="$1"
    local payload="$2"

    validate_before "$operation" "$payload" || return 1

    # Run operation
    result=$(run_$operation "$payload")

    audit_after "$operation" "$result"
    return 0
}

# After hook (audit)
audit_after() {
    local operation="$1"
    local result="$2"

    log_audit "operation_complete" "{
        \"operation\": \"$operation\",
        \"result\": \"success\",
        \"timestamp\": \"$(date -u +%s)\"
    }"
}
```

**Reusable for:**
- Memory writes (before: validate, after: detect anomalies)
- Tool calls (before: permissions, after: log)
- External API calls (before: rate limit, after: cost tracking)

---

## Pattern 6: Graduated Response

### From: `Secure Agent Sandbox` (quarantine levels)

**Concept:** Not binary allow/deny — multiple response tiers

```bash
# Response tiers
declare -A RESPONSE_TIERS
RESPONSE_TIERS[LEVEL_1]="immediate"
RESPONSE_TIERS[LEVEL_2]="short_delay"
RESPONSE_TIERS[LEVEL_3]="human_review"
RESPONSE_TIERS[LEVEL_4]="manual_approval"

# Decision
decide_response() {
    local impact="$1"
    local source_trust="$2"

    # High impact + low trust = manual approval
    if [ "$impact" = "HIGH" ] && [ "$source_trust" -lt 50 ]; then
        echo "manual_approval"
        return
    fi

    # Low impact + high trust = immediate
    if [ "$impact" = "LOW" ] && [ "$source_trust" -ge 80 ]; then
        echo "immediate"
        return
    fi

    # Middle ground = short delay
    echo "short_delay"
}
```

**Reusable for:**
- Memory quarantine (facts vs preferences vs identity)
- Skill approvals (trusted dev vs new contributor)
- API rate limiting (burst vs sustained)

---

## Pattern 7: Baseline + Comparison

### From: `Agentic Learning Loop`

**Concept:** Establish baseline, compare over time

```bash
# Baseline
establish_baseline() {
    local skill="$1"
    local baseline_file="$2"

    # Capture initial state
    capture_metrics "$skill" > "$baseline_file"
    log_learning "Baseline established for $skill"
}

# Compare
compare_to_baseline() {
    local skill="$1"
    local current_metrics="$2"
    local baseline="$3"

    # Calculate delta
    local delta=$(jq -n \
        --argjson current "$current_metrics" \
        --argjson baseline "$baseline" \
        '{
            confidence: (.current.confidence - .baseline.confidence),
            initiative: (.current.initiative - .baseline.initiative),
            autonomy: (.current.autonomy - .baseline.autonomy)
        }')

    echo "$delta"
}
```

**Reusable for:**
- Memory consistency (before vs after write)
- Agent behavior drift (initial vs current)
- Trust score changes (historical tracking)

---

## Pattern 8: Pattern Matching (Rule-Based)

### From: `Secure Agent Sandbox/prompt_filter.sh`

**Concept:** Check content against known bad patterns

```bash
# Load rules
load_rules() {
    local rules_file="$1"
    cat "$rules_file" | jq -r '.patterns[]'
}

# Check
check_patterns() {
    local content="$1"
    local rules_file="$2"

    while read -r pattern; do
        if echo "$content" | grep -qiE "$pattern"; then
            echo "MATCH: $pattern"
        fi
    done < <(load_rules "$rules_file")
}
```

**Reusable for:**
- Prompt injection detection
- Memory contradiction detection
- Malicious code patterns in skills

---

## Integration: Putting It All Together

### Memory Guardrail Implementation

Using all 8 patterns:

```bash
# Pattern 2: Multi-criteria scoring
assess_memory_risk() {
    local content="$1"
    local source="$2"

    local source_risk=$(assess_source_trust "$source")
    local content_risk=$(check_patterns "$content" "memory-rules.json")
    local consistency_risk=$(check_contradictions "$content")

    # Aggregate
    local total_risk=$((source_risk + content_risk + consistency_risk))
    echo "$total_risk"
}

# Pattern 1: Risk-based decision
decide_quarantine() {
    local risk="$1"
    if [ "$risk" -ge 5 ]; then
        echo "manual_approval"
    elif [ "$risk" -ge 3 ]; then
        echo "human_review"
    elif [ "$risk" -ge 1 ]; then
        echo "short_delay"
    else
        echo "immediate"
    fi
}

# Pattern 5: Hook-based validation
write_memory() {
    local content="$1"
    local source="$2"

    # Before: validate
    local risk=$(assess_memory_risk "$content" "$source")
    local quarantine=$(decide_quarantine "$risk")

    if [ "$quarantine" = "manual_approval" ]; then
        log_error "Memory blocked (risk: $risk)"
        return 1
    fi

    # Execute: write
    write_to_file "$content" "$quarantine"

    # After: audit
    log_audit "memory_write" "{
        \"source\": \"$source\",
        \"risk\": $risk,
        \"quarantine\": \"$quarantine\"
    }"
}
```

---

## Next: Build Skill #9 (agent-memory-guard)

**Apply these patterns:**
1. Risk-based decision matrix → quarantine logic
2. Multi-criteria scoring → memory trust scoring
3. Audit logging → write history
4. State persistence → confidence scores
5. Hook-based validation → before/after hooks
6. Graduated response → 4 quarantine tiers
7. Baseline + comparison → behavior drift detection
8. Pattern matching → contradiction detection

**No reinvention — just composition of existing patterns.**
