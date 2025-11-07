# ✅ VALIDATION GUIDE - No Mocks, Real Tests

**Each step must pass specific validation tests. No assumptions.**

---

## Validation Philosophy

- **No mocks**: Every test hits real services
- **No fallbacks**: Test must pass or fail clearly
- **Specific metrics**: Each step has measurable success criteria
- **Fail fast**: Stop if critical step fails

---

## Automated Validation

### Run Full Test Suite

```bash
./scripts/validate.sh
```

**What it tests:**
1. ✓ VM network connectivity (ping + SSH)
2. ✓ Docker installation (versions)
3. ✓ Container running (status, name)
4. ✓ Web app public access (HTTP 200)
5. ✓ n8n internal only (blocked from outside)
6. ✓ Both processes running (n8n + web)
7. ✓ Environment variables set
8. ✓ No errors in logs
9. ✓ System resources (disk, memory)
10. ✓ Correct ports listening

**Exit codes:**
- `0` = All tests passed
- `1` = Test(s) failed

---

## Manual Validation Per Step

### Step 1: OCI CLI Setup

**Test:**
```bash
oci iam region list
```

**Expected:** List of OCI regions (no error)

**Validates:**
- ✓ OCI CLI installed
- ✓ Configuration correct
- ✓ API credentials valid

**Fail if:** Error message or command not found

---

### Step 2: VM Creation (setup-oci.sh)

**Test 1: VM exists**
```bash
VM_ID=$(oci compute instance list \
  --compartment-id $COMPARTMENT_OCID \
  --display-name $VM_DISPLAY_NAME \
  --lifecycle-state RUNNING \
  --query 'data[0].id' --raw-output)

[ -z "$VM_ID" ] && echo "FAIL: VM not created" || echo "PASS: VM exists"
```

**Expected:** PASS with VM OCID

**Test 2: IP assigned**
```bash
cat .vm-ip
```

**Expected:** Valid IP address (xxx.xxx.xxx.xxx)

**Test 3: Reachability**
```bash
ping -c 1 $(cat .vm-ip)
```

**Expected:** 1 packet received, 0% loss

**Test 4: SSH works**
```bash
ssh -o ConnectTimeout=5 ubuntu@$(cat .vm-ip) "echo 'SSH OK'"
```

**Expected:** Output "SSH OK"

**Test 5: Firewall rules**
```bash
# Port 3000 open
curl -s --connect-timeout 5 http://$(cat .vm-ip):3000 || echo "Port 3000 status: $?"

# Port 5678 blocked (should timeout)
timeout 3 curl http://$(cat .vm-ip):5678 || echo "PASS: Port 5678 blocked"
```

**Expected:**
- Port 3000: Connection (may be empty response before deploy)
- Port 5678: Connection timeout (blocked)

**Validates:**
- ✓ VM in RUNNING state
- ✓ Public IP assigned
- ✓ Network reachable
- ✓ SSH configured
- ✓ Only web port exposed

**Fail if:**
- VM not in RUNNING state
- No IP in .vm-ip file
- Ping fails
- SSH refuses connection
- Port 5678 accessible from outside

---

### Step 3: Docker Installation (during deploy.sh)

**Test 1: Docker version**
```bash
ssh ubuntu@$(cat .vm-ip) "docker --version"
```

**Expected:** Docker version 20.x or higher

**Test 2: Compose version**
```bash
ssh ubuntu@$(cat .vm-ip) "docker-compose --version"
```

**Expected:** Docker Compose version 2.x or higher

**Test 3: User in docker group**
```bash
ssh ubuntu@$(cat .vm-ip) "docker ps"
```

**Expected:** Empty list (no permission error)

**Validates:**
- ✓ Docker installed
- ✓ Compose installed
- ✓ Permissions configured

**Fail if:**
- Command not found
- Permission denied
- Version too old (<20.x for Docker, <2.x for Compose)

---

### Step 4: Container Build & Deploy

**Test 1: Image built**
```bash
ssh ubuntu@$(cat .vm-ip) "docker images | grep n8n-oracle-cloud_app"
```

**Expected:** Image listed with recent timestamp

**Test 2: Container running**
```bash
ssh ubuntu@$(cat .vm-ip) "docker ps --filter name=web-n8n-app --format '{{.Status}}'"
```

**Expected:** "Up X seconds/minutes" (not "Restarting")

**Test 3: Container count**
```bash
CONTAINERS=$(ssh ubuntu@$(cat .vm-ip) "docker ps -q | wc -l")
[ "$CONTAINERS" -eq "1" ] && echo "PASS" || echo "FAIL: Expected 1 container, got $CONTAINERS"
```

**Expected:** Exactly 1 container

**Test 4: Health check passing**
```bash
ssh ubuntu@$(cat .vm-ip) "docker inspect web-n8n-app --format='{{.State.Health.Status}}'"
```

**Expected:** "healthy" (after 40s startup time)

**Validates:**
- ✓ Image built successfully
- ✓ Single container running
- ✓ Container not crash-looping
- ✓ Health check passing

**Fail if:**
- No image built
- Container in "Restarting" state
- Multiple containers running
- Health check "unhealthy"

---

### Step 5: Web App Validation

**Test 1: HTTP Response**
```bash
curl -s -o /dev/null -w "%{http_code}" http://$(cat .vm-ip):3000
```

**Expected:** `200`

**Test 2: Health endpoint**
```bash
curl -s http://$(cat .vm-ip):3000/health | grep -q "ok" && echo "PASS" || echo "FAIL"
```

**Expected:** PASS (contains "ok")

**Test 3: Response time**
```bash
TIME=$(curl -o /dev/null -s -w '%{time_total}' http://$(cat .vm-ip):3000)
echo "Response time: ${TIME}s"
# Should be < 2 seconds
```

**Expected:** < 2.0 seconds

**Test 4: Content served**
```bash
CONTENT=$(curl -s http://$(cat .vm-ip):3000)
[ -z "$CONTENT" ] && echo "FAIL: Empty response" || echo "PASS: Content served"
```

**Expected:** PASS (non-empty response)

**Validates:**
- ✓ Web server responding
- ✓ HTTP 200 status
- ✓ Health endpoint works
- ✓ Fast response time
- ✓ Content delivered

**Fail if:**
- HTTP status not 200
- Connection refused
- Empty response
- Timeout (>5s)
- Health endpoint missing

---

### Step 6: n8n Validation

**Test 1: n8n NOT public**
```bash
timeout 3 curl http://$(cat .vm-ip):5678 && echo "FAIL: n8n exposed!" || echo "PASS: n8n blocked"
```

**Expected:** PASS (connection timeout)

**Test 2: n8n internal access**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app curl -s -o /dev/null -w '%{http_code}' http://localhost:5678"
```

**Expected:** `200` or `401` (both mean n8n is running)

**Test 3: n8n process running**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app ps aux | grep -v grep | grep 'n8n start'"
```

**Expected:** Process line containing "n8n start"

**Test 4: n8n webhook test**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app curl -s -o /dev/null -w '%{http_code}' http://localhost:5678/healthz"
```

**Expected:** `200`

**Validates:**
- ✓ n8n NOT accessible from internet
- ✓ n8n running internally
- ✓ n8n process active
- ✓ n8n API responding

**Fail if:**
- Port 5678 accessible from outside
- n8n not responding internally
- Process not found
- Health endpoint fails

---

### Step 7: Inter-Process Communication

**Test 1: Web can reach n8n**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app sh -c 'curl -s -o /dev/null -w \"%{http_code}\" http://localhost:5678'"
```

**Expected:** `200` or `401`

**Test 2: Create test workflow (manual)**
```bash
# SSH tunnel to n8n
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)

# In another terminal, test webhook
curl -X POST http://localhost:5678/webhook-test/test \
  -H "Content-Type: application/json" \
  -d '{"test": "data"}'
```

**Expected:** JSON response from n8n

**Validates:**
- ✓ Web app can call n8n
- ✓ n8n webhooks working
- ✓ localhost communication works

**Fail if:**
- Connection refused
- Timeout
- No response from n8n

---

### Step 8: Environment Variables

**Test 1: Critical vars set**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app printenv | grep -E '(SUPABASE_URL|N8N_INTERNAL_URL|PORT)'"
```

**Expected:** All three variables present

**Test 2: Values correct**
```bash
N8N_URL=$(ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app printenv N8N_INTERNAL_URL")
[ "$N8N_URL" = "http://localhost:5678" ] && echo "PASS" || echo "FAIL: Wrong N8N_URL: $N8N_URL"
```

**Expected:** PASS

**Validates:**
- ✓ Environment loaded
- ✓ URLs configured correctly
- ✓ Supabase credentials present

**Fail if:**
- Variables missing
- Wrong values
- Empty strings

---

### Step 9: Log Analysis

**Test 1: No critical errors**
```bash
ERROR_COUNT=$(ssh ubuntu@$(cat .vm-ip) "cd ~/app && docker-compose logs | grep -i 'fatal\|error' | grep -v 'level=error' | wc -l")
[ "$ERROR_COUNT" -lt "3" ] && echo "PASS" || echo "FAIL: $ERROR_COUNT errors"
```

**Expected:** < 3 errors

**Test 2: Services started**
```bash
ssh ubuntu@$(cat .vm-ip) "cd ~/app && docker-compose logs | grep -E '(listening|started|ready)'"
```

**Expected:** Lines showing services started

**Test 3: Recent activity**
```bash
ssh ubuntu@$(cat .vm-ip) "cd ~/app && docker-compose logs --since 1m | wc -l"
```

**Expected:** > 0 (container is active)

**Validates:**
- ✓ No critical errors
- ✓ Services initialized
- ✓ Container active

**Fail if:**
- Many errors in logs
- No startup messages
- Container silent (crashed)

---

### Step 10: System Resources

**Test 1: Disk space**
```bash
DISK=$(ssh ubuntu@$(cat .vm-ip) "df -h / | tail -1 | awk '{print \$5}' | sed 's/%//'")
[ "$DISK" -lt "80" ] && echo "PASS" || echo "WARN: Disk ${DISK}%"
```

**Expected:** < 80%

**Test 2: Memory**
```bash
MEM=$(ssh ubuntu@$(cat .vm-ip) "free | grep Mem | awk '{printf \"%.0f\", \$3/\$2 * 100}'")
[ "$MEM" -lt "90" ] && echo "PASS" || echo "WARN: Memory ${MEM}%"
```

**Expected:** < 90%

**Test 3: CPU idle**
```bash
ssh ubuntu@$(cat .vm-ip) "top -bn1 | grep 'Cpu(s)' | awk '{print \$8}'"
```

**Expected:** > 50% idle

**Validates:**
- ✓ Enough disk space
- ✓ Memory not exhausted
- ✓ CPU not overloaded

**Fail if:**
- Disk > 90%
- Memory > 95%
- CPU 0% idle

---

## Validation Checklist

After deployment, all these must be TRUE:

### Critical (Must Pass)
- [ ] VM responds to ping
- [ ] SSH connection works
- [ ] Docker installed and running
- [ ] Exactly 1 container running
- [ ] Container status = "Up" (not "Restarting")
- [ ] Web app returns HTTP 200 at port 3000
- [ ] Health endpoint returns `{"status":"ok"}`
- [ ] Port 5678 NOT accessible from outside
- [ ] n8n responds at localhost:5678 inside container
- [ ] Both processes (web + n8n) running

### Important (Should Pass)
- [ ] .env file exists on VM
- [ ] Environment variables set correctly
- [ ] < 3 errors in container logs
- [ ] Response time < 2 seconds
- [ ] Disk usage < 80%
- [ ] Memory usage < 90%

### Optional (Nice to Have)
- [ ] SSL certificate (if domain configured)
- [ ] n8n workflows configured
- [ ] Supabase connection tested
- [ ] Backup strategy in place

---

## Quick Validation Commands

**One-liner full test:**
```bash
./scripts/validate.sh && echo "✅ ALL TESTS PASSED" || echo "❌ VALIDATION FAILED"
```

**Quick web test:**
```bash
curl -f http://$(cat .vm-ip):3000/health && echo "✅ Web OK"
```

**Quick n8n test:**
```bash
ssh ubuntu@$(cat .vm-ip) "docker exec web-n8n-app curl -sf http://localhost:5678" && echo "✅ n8n OK"
```

**Quick container test:**
```bash
ssh ubuntu@$(cat .vm-ip) "docker ps --filter name=web-n8n-app --format '{{.Status}}' | grep -q 'Up' && echo '✅ Container running'"
```

---

## Failure Scenarios & Fixes

### Web app returns 502/503
→ Container not ready. Wait 60s or check logs

### Port 3000 connection refused
→ Firewall issue. Re-run setup-oci.sh

### n8n accessible from outside
→ SECURITY BUG. Check docker-compose.yml ports

### Container keeps restarting
→ App crash. Check: `docker-compose logs`

### Health check fails
→ /health endpoint missing in web app code

### SSH times out
→ Security list doesn't allow your IP

---

## Success Criteria Summary

**MVP is working when:**
1. ✅ Web app accessible at http://VM_IP:3000
2. ✅ Returns HTTP 200 with content
3. ✅ Health endpoint works
4. ✅ n8n running but NOT public
5. ✅ No critical errors in logs
6. ✅ Container not crash-looping

**Run `./scripts/validate.sh` to verify all criteria.**
