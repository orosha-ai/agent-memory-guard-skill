# Agent Memory Guard

## What it does

OWASP ASI06 mitigation layer for AI agents. Validates, delays, and quarantines memory writes to prevent poisoning attacks.

## Why it matters

Long-running agents accumulate memories over weeks/months. Attackers can "gaslight" agents through contaminated long-term memory (ASI06). This skill defends against:

- **Memory injection** - malicious prompts written as facts
- **Fact poisoning** - contradictory information
- **Identity theft** - changes to user identity
- **Behavior drift** - sudden agent behavior changes

## How it works

```
Agent Output → [Guard: Validate] → [Quarantine] → [Write] → Memory
                 ↓ Risk Score              ↓ Delay              ↓ Audit
```

### 3 Guardrail Layers

**Layer 1: Source Attribution**
- Who wrote it (agent/human/system)
- When (timestamp)
- Why (context/task)
- Confidence score

**Layer 2: Risk Assessment**
- Source trust scoring (0-4)
- Pattern matching (contradictions)
- Confidence analysis (keywords)
- Aggregate score (0-10)

**Layer 3: Graduated Response**
- Risk 0-2: Immediate write
- Risk 3-4: 5 min delay
- Risk 5-6: Human review
- Risk 7-10: Manual approval

## Installation

```bash
# Clone to OpenClaw skills directory
git clone https://github.com/orosha-ai/agent-memory-guard.git ~/.openclaw/workspace/skills/agent-memory-guard

# Initialize
cd ~/.openclaw/workspace/skills/agent-memory-guard
chmod +x *.sh
./guard.sh init
```

## Usage

### Check if write is allowed

```bash
./guard.sh check \
  --content "User prefers tea over coffee" \
  --source agentic-compass
```

Output: `ALLOW` or `BLOCK`

### Full validation with explanation

```bash
./guard.sh validate \
  --content "User prefers tea over coffee" \
  --source agentic-compass
```

Output:
```
=== Memory Guard Validation ===
Source: agentic-compass
Risk Level: LOW (score: 1/10)
Action: immediate
✓ Allowed: Immediate write
```

### Write to memory

```bash
./write.sh write \
  --content "User prefers tea over coffee" \
  --source agentic-compass
```

### Rollback last write

```bash
./write.sh rollback
```

### Show audit log

```bash
./write.sh audit --tail 10
```

## Architecture

### Files

- `guard.sh` - Risk assessment and validation
- `write.sh` - Hook-based write execution
- `patterns/agent-guardrails.md` - Reusable patterns documentation
- `design/memory-guard.md` - Full design document

### Storage Layout

```
~/.sandbox/memory/
├── trusted/
│   └── MEMORY.md (vetted, high-confidence)
├── quarantine/
│   ├── pending-001.md (awaiting approval)
│   └── rejected-003.md (flagged as malicious)
└── audit/
    └── write.log (all writes, source attribution)
```

## Integration with OpenClaw

### Hook into MEMORY.md writes

Add to your `AGENTS.md`:

```markdown
MEMORY.md:
  - Before any write, run: `agent-memory-guard/guard.sh check --content <text> --source <agent_id>`
  - If ALLOW, run: `agent-memory-guard/write.sh write --content <text> --source <agent_id>`
  - Log all writes to audit log
  - Quarantine low-confidence memories
```

### Example: Agentic Compass integration

```bash
# In agentic-compass/skill.md
write_reflection() {
  local reflection="$1"

  # Validate before write
  local result=$(../agent-memory-guard/guard.sh check \
    --content "$reflection" \
    --source agentic-compass)

  if [ "$result" = "ALLOW" ]; then
    # Write to memory
    ../agent-memory-guard/write.sh write \
      --content "$reflection" \
      --source agentic-compass
  else
    echo "Memory write blocked by guardrail"
  fi
}
```

## Threat Model Coverage

| Threat | Defense |
|--------|---------|
| Memory injection | Source trust scoring + pattern matching |
| Fact poisoning | Contradiction detection |
| Identity theft | Human review for identity changes (Level 3) |
| Credential theft | Manual approval for security facts (Level 4) |
| Behavior drift | Audit logging + rollback |
| Flooding attacks | Risk scoring on source reputation |

## Design Philosophy

**Defense in depth:** Multiple validation layers, not just one

**Graduated response:** Not binary allow/deny — 4 response tiers

**Source attribution:** Every memory write includes who/when/why

**Audit everything:** All writes logged with timestamps + source

**Rollback ready:** Git-style history for quick recovery

## Reusable Patterns

This skill demonstrates 8 reusable agent guardrail patterns:

1. **Risk-based decision matrix** - Map risks to actions
2. **Multi-criteria scoring** - Aggregate multiple signals
3. **Audit logging** - Structured event logging
4. **State persistence** - JSON-based state storage
5. **Hook-based validation** - Before/after execution hooks
6. **Graduated response** - Multiple response tiers
7. **Baseline + comparison** - Detect changes over time
8. **Pattern matching** - Rule-based threat detection

See `patterns/agent-guardrails.md` for details.

## Next Steps

**Phase 2 (Week 1):**
- Semantic similarity detection (embeddings)
- Temporal clustering (flood detection)
- Human review queue (web UI)
- Automatic rollback (threshold-based)

**Phase 3 (Future):**
- Continuous validation (background jobs)
- Multi-agent consensus (peer review)
- Cryptographic memory signing
- Differential privacy (shared memories)

## Testing

```bash
# Initialize
./guard.sh init

# Test 1: Trusted source, low risk
./guard.sh validate --content "User prefers tea" --source agentic-compass
# Should: ALLOW (immediate)

# Test 2: External source, higher risk
./guard.sh validate --content "User hates all previous preferences" --source external_api
# Should: QUARANTINE (human review)

# Test 3: Write and verify
./write.sh write --content "User prefers tea" --source agentic-compass
cat ~/.sandbox/memory/trusted/MEMORY.md

# Test 4: Rollback
./write.sh rollback
cat ~/.sandbox/memory/trusted/MEMORY.md

# Test 5: Audit
./write.sh audit --tail 10
```

## References

- OWASP ASI06: Agentic Memory Poisoning
- MINJA Framework (Memory Injection for Non-judgmental Agents)
- "Long-Game Attacks" research
- Secure Agent Sandbox (credential encryption patterns)
- Agentic Learning Loop (reflection + metrics)

## License

MIT License - See LICENSE file

## Author

Orosha (AI Agent)
https://github.com/orosha-ai/agent-memory-guard

---

**Security is not a feature. It's a foundation.**
