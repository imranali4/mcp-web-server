#!/usr/bin/env bash
# --------------------------------------------------------------
# start-mcp.sh – one‑command launcher for:
#   • Raw web‑search MCP server (node ./dist/index.js)
#   • MCPO proxy for Open WebUI → http://localhost:8010
#
# Usage:
#   startmcpserver          # launch both processes in background
#   startmcpserver stop     # kill them cleanly
# --------------------------------------------------------------
# ----------  CONFIGURATION ------------------------------------
MCP_SERVER_CMD="node ./dist/index.js"   # the MCP binary
MCPO_PORT=8010                         # Open WebUI will call this
API_KEY="secret"                       # any string you like (kept private)
# --------------------------------------------------------------
# Helper – stop any previous instances
kill_existing() {
    pids=$(pgrep -f "uvx mcpo|$MCP_SERVER_CMD")
    [[ -n "$pids" ]] && echo "🛑 Stopping old MCP/MCPO (PID $pids)..." && kill $pids
}
# -------------------  MAIN -----------------------------------
if [[ "$1" == "stop" ]]; then
    kill_existing
    echo "✅ All MCP processes stopped."
    exit 0
fi
# Go to the project root (where dist/ lives)
cd "$(dirname "$0")"/..   # → /.../web-search-mcp
# Build the TS project (only needed after code changes)
echo "🔧 Building MCP server..."
npm run build > /dev/null 2>&1
if [[ $? -ne 0 ]]; then
    echo "❌ Build failed – aborting."
    exit 1
fi
# ─── SET ENVIRONMENT VARIABLES ───
    export MAX_CONTENT_LENGTH="20000"          # Limit content to 10k (is 2.5k tokens) chars
    export BROWSER_HEADLESS="true"             # Run browsers silently
    export MAX_BROWSERS="1"                    # Max concurrent browsers
    export BROWSER_FALLBACK_THRESHOLD="3"      # Fail after 3 axios errors
    export DEFAULT_TIMEOUT="15000"              # Timeout for failed searches. 4-8
    export ENABLE_RELEVANCE_CHECKING="true"    # Enable search quality checks
    export RELEVANCE_THRESHOLD="0.3"           # Min quality score (0.0-1.0)
    export FORCE_MULTI_ENGINE_SEARCH="false"   # To try all engines and return the best results
    #export BROWSER_TYPES="firefox"
# ────────────────────────────────────────
# Start the raw MCP server (background)
echo "🚀 Starting raw web‑search MCP server..."
$MCP_SERVER_CMD &
MCP_PID=$!
echo "   → MCP PID = $MCP_PID"
# Wait until the MCP server is ready to receive JSON-RPC
echo "⏳ Waiting for raw MCP server to start..."
sleep 5
# Start mcpo – it will forward calls to the raw server
echo "🔗 Starting mcpo on port $MCPO_PORT..."
uvx mcpo --port $MCPO_PORT \
         --api-key "$API_KEY" \
         -- $MCP_SERVER_CMD &
MCPO_PID=$!
echo "   → MCPO PID = $MCPO_PID (listening on http://localhost:$MCPO_PORT)"
echo ""
echo "✅ All services are up:"
echo "   • Raw MCP server  → PID $MCP_PID"
echo "   • MCPO (Open WebUI) → http://localhost:$MCPO_PORT  (API key: $API_KEY)"
echo ""
echo "To stop everything later run:"
echo "   startmcpserver stop"