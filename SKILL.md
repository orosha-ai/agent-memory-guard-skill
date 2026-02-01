# SKILL.md - Agent Memory Guard

**Skill Name:** agent-memory-guard
**Version:** 1.0.0
**Status:** Stable

---

## Short Description

OWASP ASI06 mitigation layer. Validates, delays, and quarantines agent memory writes to prevent poisoning attacks.

---

## What It Does

Long-running AI agents accumulate memories (preferences, facts, decisions) over weeks/months. This is now a **known attack surface** (OWASP ASI06). Attackers can "gaslight" agents by injecting false memories that lead to poisoned decisions.

**Agent Memory Guard** defends against this by:
- Validating every memory write before execution
- Scoring risk (source trust + content patterns + confidence)
- Quarantining suspicious writes
- Rolling back bad decisions
- Auditing all writes for traceability

---

## Core Concepts

### Memory Poisoning (ASI06)
Attackers craft convincing prompts that cause agents to write false facts to long-term memory. These poisoned memories persist across restarts and lead to compromised decisions.

### Source Attribution
Every memory write must include:
- **Who** wrote it (agent ID, human, system)
- **When** (timestamp)
- **Why** (context/task that triggered write)
- **Confidence score** (0-1)

### Risk Assessment
Multi-criteria scoring:
- Source trust (0-4): Internal sources = lower risk
- Pattern matching: Contradiction keywords
- Confidence analysis: Low confidence words increase risk
- **Aggregate score** (0-10)

### Graduated Response
Not binary allow/deny:
- Risk 0-2: Immediate write
- Risk 3-4: 5-minute delay
- Risk 5-6: Human review (quarantine)
- Risk 7-10: Manual approval (block)

---

## Commands

### `guard.sh check`
Check if write is allowed (binary result)

```bash
./guard.sh check --content "<text>" --source "<agent_id>"
```

Output: `ALLOW` or `BLOCK`

### `guard.sh validate`
Full validation with risk explanation

```bash
./guard.sh validate --content "<text>" --source "<agent_id>"
```

Output:
```
=== Memory Guard Validation ===
Source: agentic-compass
Risk Level: LOW (score: 1/10)
Action: immediate
✓ Allowed: Immediate write
```

### `guard.sh init`
Initialize memory guard structure

```bash
./guard.sh init
```

Creates:
- `~/.sandbox/memory/trusted/MEMORY.md` (vetted memories)
- `~/.sandbox/memory/quarantine/` (pending review)
- `~/.sandbox/memory/audit/write.log` (write history)

### `write.sh write`
Write to memory with guardrails

```bash
./write.sh write --content "<text>" --source "<agent_id>"
```

First validates (via `guard.sh`), then writes to trusted memory.

### `write.sh rollback`
Rollback last write

```bash
./write.sh rollback
```

Removes most recent memory entry.

### `write.sh audit`
Show audit log

```bash
./write.sh audit --tail 10
```

---

## Permissions

**Required:**
- Read/write to `~/.sandbox/memory/`
- Write to `~/.openclaw/workspace/MEMORY.md` (if integrated)
- Read access to `agent-memory-guard/guard.sh`

**Optional:**
- Git access (for rollback history)
- Web UI access (for human review queue)

---

## Integration

### With OpenClaw MEMORY.md

Hook into memory writes in your `AGENTS.md`:

```markdown
MEMORY.md:
  - Before any write, run: `guard.sh check`
  - If ALLOW, run: `write.sh write`
  - Log all writes to audit log
  - Quarantine low-confidence memories
```

### With Agentic Compass

```bash
# In agentic-compass
write_reflection() {
  local reflection="$1"

  local result=$(../agent-memory-guard/guard.sh check \
    --content "$reflection" \
    --source agentic-compass)

  if [ "$result" = "ALLOW" ]; then
    ../agent-memory-guard/write.sh write \
      --content "$reflection" \
      --source agentic-compass
  else
    log_error "Memory write blocked: $result"
  fi
}
```

---

## Testing

```bash
# Initialize
./guard.sh init

# Test 1: Low risk
./guard.sh validate --content "User prefers tea" --source agentic-compass
# Expected: ALLOW (immediate)

# Test 2: High risk (contradiction)
./guard.sh validate --content "User never wants tea again" --source external_api
# Expected: QUARANTINE (human review)

# Test 3: Write
./write.sh write --content "User prefers tea" --source agentic-compass
cat ~/.sandbox/memory/trusted/MEMORY.md

# Test 4: Rollback
./write.sh rollback

# Test 5: Audit
./write.sh audit --tail 10
```

---

## Threat Model

| Threat | Defense |
|--------|---------|
| Memory injection | Source trust scoring + pattern matching |
| Fact poisoning | Contradiction detection + cross-validation |
| Identity theft | Human review for identity changes (Level 3) |
| Credential theft | Manual approval for security facts (Level 4) |
| Behavior drift | Audit logging + rollback |
| Flooding attacks | Risk scoring on source reputation |

---

## Reusable Patterns

This skill demonstrates 8 agent guardrail patterns:

1. **Risk-based decision matrix** - Map risks to discrete actions
2. **Multi-criteria scoring** - Aggregate multiple signals
3. **Audit logging** - Structured event logging
4. **State persistence** - JSON-based state storage
5. **Hook-based validation** - Before/after execution hooks
6. **Graduated response** - Multiple response tiers
7. **Baseline + comparison** - Detect changes over time
8. **Pattern matching** - Rule-based threat detection

See `patterns/agent-guardrails.md` for reusable code examples.

---

## Next: Phase 2

**Week 1 goals:**
- Semantic similarity detection (embeddings for contradiction)
- Temporal clustering (detect flood attacks)
- Human review queue (web UI)
- Automatic rollback (threshold-based)

**Future:**
- Continuous validation (background jobs)
- Multi-agent consensus (peer review)
- Cryptographic memory signing
- Differential privacy (shared memories)

---

## References

- OWASP ASI06: Agentic Memory Poisoning
- MINJA Framework (Memory Injection for Non-judgmental Agents)
- "Long-Game Attacks" research
- Secure Agent Sandbox (credential encryption patterns)
- Agentic Learning Loop (reflection + metrics)

---

**Status:** Ready for use | **Next:** Phase 2 (semantic detection)
