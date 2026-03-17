#!/usr/bin/env bash
# warmup_ollama.sh - Pre-load Ollama models into memory for faster lab responses
#
# Ollama loads models on first use, causing a 10-30s delay. This script
# sends a trivial prompt to each model so they're already in memory when
# lab exercises begin. It also sets keep_alive to 45 minutes so models
# stay resident throughout a typical lab session.

set -euo pipefail

OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:11434}"
KEEP_ALIVE="45m"
WARMUP_PROMPT="Hi"

# Models used in labs.md, ordered by priority
MODELS=(
    "llama3.2:3b"
    "llama3.2:1b"
    "llama3.2:latest"
)

# ---- Helpers ----

check_ollama() {
    if ! curl -sf "${OLLAMA_HOST}/api/tags" > /dev/null 2>&1; then
        echo "ERROR: Ollama is not running at ${OLLAMA_HOST}"
        echo "Start it first with: ./scripts/startup_ollama.sh"
        exit 1
    fi
}

warmup_model() {
    local model="$1"
    local start_time end_time elapsed

    # Check if the model is available locally
    if ! ollama list 2>/dev/null | grep -q "${model}"; then
        echo "  ⚠ ${model} not found locally — skipping (pull it with: ollama pull ${model})"
        return 0
    fi

    echo -n "  Loading ${model} into memory..."
    start_time=$(date +%s)

    # Send a minimal prompt to force the model into memory.
    # - stream: false  → wait for full response (simpler parsing)
    # - keep_alive     → how long to keep the model loaded after this request
    # - num_predict: 1 → generate only 1 token (fastest possible inference)
    response=$(curl -sf "${OLLAMA_HOST}/api/generate" \
        -d "{
            \"model\": \"${model}\",
            \"prompt\": \"${WARMUP_PROMPT}\",
            \"stream\": false,
            \"keep_alive\": \"${KEEP_ALIVE}\",
            \"options\": { \"num_predict\": 1 }
        }" 2>&1) || {
        echo " FAILED"
        echo "    curl error: ${response}"
        return 1
    }

    end_time=$(date +%s)
    elapsed=$((end_time - start_time))
    echo " done (${elapsed}s, staying loaded for ${KEEP_ALIVE})"
}

# ---- Main ----

echo "========================================"
echo "Ollama Warmup — Pre-loading Models"
echo "========================================"
echo ""
echo "Models will stay in memory for ${KEEP_ALIVE} after warmup."
echo ""

check_ollama

loaded=0
failed=0

for model in "${MODELS[@]}"; do
    if warmup_model "${model}"; then
        ((loaded++))
    else
        ((failed++))
    fi
done

echo ""
if [ "${failed}" -eq 0 ]; then
    echo "✓ ${loaded} model(s) warmed up and ready."
else
    echo "⚠ ${loaded} model(s) warmed up, ${failed} failed."
fi

echo ""
echo "Tip: Re-run this script if models get evicted after ${KEEP_ALIVE} of inactivity."
echo "========================================"
