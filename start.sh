#!/bin/bash
set -e

echo "Starting n8n in background..."
n8n start &
N8N_PID=$!

echo "Waiting 10 seconds for n8n to initialize..."
sleep 10

echo "Starting web app..."
cd /app/web
node index.js &
WEB_PID=$!

echo "Both services started:"
echo "  n8n PID: $N8N_PID (internal :5678)"
echo "  web PID: $WEB_PID (exposed :3000)"

# Keep container running and monitor processes
wait -n

# Exit if any process dies
exit $?
