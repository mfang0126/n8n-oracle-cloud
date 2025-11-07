#!/bin/bash
set -e

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

pass() { echo -e "${GREEN}✓${NC} $1"; }
fail() { echo -e "${RED}✗${NC} $1"; exit 1; }
warn() { echo -e "${YELLOW}⚠${NC} $1"; }
test_step() { echo -e "\n${YELLOW}Testing:${NC} $1"; }

# Check VM IP exists
if [ ! -f .vm-ip ]; then
    fail ".vm-ip file not found. Run setup-oci.sh first."
fi

VM_IP=$(cat .vm-ip)

echo "=========================================="
echo "  VALIDATION TEST SUITE"
echo "  Target: $VM_IP"
echo "=========================================="

# ============================================
# STEP 1: Network Connectivity
# ============================================
test_step "Step 1: Network connectivity to VM"

if ping -c 1 -W 2 $VM_IP > /dev/null 2>&1; then
    pass "VM is reachable via ping"
else
    fail "Cannot ping VM at $VM_IP"
fi

if ssh -o ConnectTimeout=5 -o StrictHostKeyChecking=no ubuntu@$VM_IP "echo 'SSH OK'" > /dev/null 2>&1; then
    pass "SSH connection works"
else
    fail "Cannot SSH to $VM_IP"
fi

# ============================================
# STEP 2: Docker Installation
# ============================================
test_step "Step 2: Docker environment"

DOCKER_VERSION=$(ssh ubuntu@$VM_IP "docker --version 2>/dev/null" || echo "")
if [ -z "$DOCKER_VERSION" ]; then
    fail "Docker is not installed"
else
    pass "Docker installed: $DOCKER_VERSION"
fi

COMPOSE_VERSION=$(ssh ubuntu@$VM_IP "docker-compose --version 2>/dev/null" || echo "")
if [ -z "$COMPOSE_VERSION" ]; then
    fail "Docker Compose is not installed"
else
    pass "Docker Compose installed: $COMPOSE_VERSION"
fi

# ============================================
# STEP 3: Container Status
# ============================================
test_step "Step 3: Container running state"

CONTAINER_COUNT=$(ssh ubuntu@$VM_IP "docker ps -q | wc -l" 2>/dev/null || echo "0")
if [ "$CONTAINER_COUNT" -eq "0" ]; then
    fail "No containers running"
elif [ "$CONTAINER_COUNT" -eq "1" ]; then
    pass "1 container running (expected)"
else
    warn "$CONTAINER_COUNT containers running (expected 1)"
fi

CONTAINER_NAME=$(ssh ubuntu@$VM_IP "docker ps --format '{{.Names}}'" 2>/dev/null || echo "")
if [ "$CONTAINER_NAME" = "web-n8n-app" ]; then
    pass "Container name correct: web-n8n-app"
else
    fail "Container name wrong: $CONTAINER_NAME (expected: web-n8n-app)"
fi

CONTAINER_STATUS=$(ssh ubuntu@$VM_IP "docker ps --filter name=web-n8n-app --format '{{.Status}}'" 2>/dev/null || echo "")
if [[ "$CONTAINER_STATUS" == *"Up"* ]]; then
    pass "Container is Up: $CONTAINER_STATUS"
else
    fail "Container not running properly: $CONTAINER_STATUS"
fi

# ============================================
# STEP 4: Web App (Port 3000)
# ============================================
test_step "Step 4: Web app accessibility"

# Test from outside (public)
HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 http://$VM_IP:3000 || echo "000")
if [ "$HTTP_STATUS" = "200" ]; then
    pass "Web app responds with HTTP 200 (public port 3000)"
elif [ "$HTTP_STATUS" = "000" ]; then
    fail "Cannot connect to web app on port 3000 (connection refused)"
else
    fail "Web app returned HTTP $HTTP_STATUS (expected 200)"
fi

# Test health endpoint
HEALTH_RESPONSE=$(curl -s http://$VM_IP:3000/health 2>/dev/null || echo "")
if [[ "$HEALTH_RESPONSE" == *"ok"* ]]; then
    pass "Health endpoint returns 'ok'"
else
    fail "Health endpoint failed or not found: $HEALTH_RESPONSE"
fi

# ============================================
# STEP 5: n8n (Port 5678 - Internal Only)
# ============================================
test_step "Step 5: n8n internal accessibility"

# Test n8n is NOT accessible from outside (should fail)
N8N_EXTERNAL=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 3 http://$VM_IP:5678 2>/dev/null || echo "000")
if [ "$N8N_EXTERNAL" = "000" ]; then
    pass "n8n NOT accessible from outside (port 5678 blocked - correct)"
else
    fail "n8n is publicly accessible on port 5678 (SECURITY ISSUE)"
fi

# Test n8n IS accessible from inside container
N8N_INTERNAL=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app curl -s -o /dev/null -w '%{http_code}' http://localhost:5678 2>/dev/null" || echo "000")
if [ "$N8N_INTERNAL" = "200" ] || [ "$N8N_INTERNAL" = "401" ]; then
    pass "n8n accessible internally (localhost:5678 returns $N8N_INTERNAL)"
else
    fail "n8n not running inside container (expected 200/401, got $N8N_INTERNAL)"
fi

# ============================================
# STEP 6: Process Status Inside Container
# ============================================
test_step "Step 6: Processes inside container"

# Check n8n process
N8N_PROCESS=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app ps aux | grep -v grep | grep 'n8n' || echo ''" 2>/dev/null)
if [ -z "$N8N_PROCESS" ]; then
    fail "n8n process not running inside container"
else
    pass "n8n process running"
fi

# Check web process (node)
WEB_PROCESS=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app ps aux | grep -v grep | grep 'node.*web' || echo ''" 2>/dev/null)
if [ -z "$WEB_PROCESS" ]; then
    fail "Web app process not running inside container"
else
    pass "Web app process running"
fi

# Check supervisor
SUPERVISOR_PROCESS=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app ps aux | grep -v grep | grep 'supervisord' || echo ''" 2>/dev/null)
if [ -z "$SUPERVISOR_PROCESS" ]; then
    warn "Supervisor not found (may be using start.sh instead)"
else
    pass "Supervisor process running"
fi

# ============================================
# STEP 7: Environment Variables
# ============================================
test_step "Step 7: Environment configuration"

# Check .env file exists on VM
ENV_EXISTS=$(ssh ubuntu@$VM_IP "test -f ~/app/.env && echo 'yes' || echo 'no'" 2>/dev/null)
if [ "$ENV_EXISTS" = "yes" ]; then
    pass ".env file exists on VM"
else
    fail ".env file missing on VM"
fi

# Check critical env vars are set in container
SUPABASE_URL=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app printenv SUPABASE_URL 2>/dev/null" || echo "")
if [ -z "$SUPABASE_URL" ]; then
    warn "SUPABASE_URL not set (may not be using Supabase)"
else
    pass "SUPABASE_URL configured: ${SUPABASE_URL:0:30}..."
fi

N8N_INTERNAL_URL=$(ssh ubuntu@$VM_IP "docker exec web-n8n-app printenv N8N_INTERNAL_URL 2>/dev/null" || echo "")
if [ "$N8N_INTERNAL_URL" = "http://localhost:5678" ]; then
    pass "N8N_INTERNAL_URL correctly set"
else
    warn "N8N_INTERNAL_URL not set (got: $N8N_INTERNAL_URL)"
fi

# ============================================
# STEP 8: Container Logs Check
# ============================================
test_step "Step 8: Container logs (last 20 lines)"

ERROR_COUNT=$(ssh ubuntu@$VM_IP "cd ~/app && docker-compose logs --tail=50 2>/dev/null | grep -i 'error\|fatal\|exception' | wc -l" || echo "999")
if [ "$ERROR_COUNT" -eq "0" ]; then
    pass "No errors in recent logs"
elif [ "$ERROR_COUNT" -lt "3" ]; then
    warn "$ERROR_COUNT error(s) found in logs (review recommended)"
else
    fail "$ERROR_COUNT errors in logs - check: ssh ubuntu@$VM_IP 'cd ~/app && docker-compose logs'"
fi

# Show last few log lines
echo ""
echo "Last 5 log lines:"
ssh ubuntu@$VM_IP "cd ~/app && docker-compose logs --tail=5 2>/dev/null" | sed 's/^/  /'

# ============================================
# STEP 9: Disk Space
# ============================================
test_step "Step 9: System resources"

DISK_USAGE=$(ssh ubuntu@$VM_IP "df -h / | tail -1 | awk '{print \$5}' | sed 's/%//'" 2>/dev/null || echo "100")
if [ "$DISK_USAGE" -lt "80" ]; then
    pass "Disk usage: ${DISK_USAGE}% (healthy)"
elif [ "$DISK_USAGE" -lt "90" ]; then
    warn "Disk usage: ${DISK_USAGE}% (monitor)"
else
    fail "Disk usage: ${DISK_USAGE}% (critical)"
fi

MEMORY_USAGE=$(ssh ubuntu@$VM_IP "free | grep Mem | awk '{printf \"%.0f\", \$3/\$2 * 100}'" 2>/dev/null || echo "100")
if [ "$MEMORY_USAGE" -lt "90" ]; then
    pass "Memory usage: ${MEMORY_USAGE}%"
else
    warn "Memory usage: ${MEMORY_USAGE}% (high)"
fi

# ============================================
# STEP 10: Ports Validation
# ============================================
test_step "Step 10: Port configuration"

# Check which ports are listening
LISTENING_PORTS=$(ssh ubuntu@$VM_IP "sudo netstat -tlnp 2>/dev/null | grep LISTEN | awk '{print \$4}' | cut -d: -f2 | sort -u" || echo "")

if echo "$LISTENING_PORTS" | grep -q "^3000$"; then
    pass "Port 3000 listening (web app)"
else
    fail "Port 3000 not listening"
fi

if echo "$LISTENING_PORTS" | grep -q "^5678$"; then
    pass "Port 5678 listening internally (n8n)"
else
    fail "Port 5678 not listening (n8n not running)"
fi

# ============================================
# SUMMARY
# ============================================
echo ""
echo "=========================================="
echo "  VALIDATION COMPLETE"
echo "=========================================="
echo ""
echo "Quick access:"
echo "  Web app:  http://$VM_IP:3000"
echo "  Health:   http://$VM_IP:3000/health"
echo "  n8n SSH:  ssh -L 5678:localhost:5678 ubuntu@$VM_IP"
echo ""
echo "Next steps:"
echo "  - Test your web app endpoints"
echo "  - Configure n8n workflows (via SSH tunnel)"
echo "  - Setup HTTPS: ./scripts/setup-ssl.sh DOMAIN EMAIL"
echo ""
