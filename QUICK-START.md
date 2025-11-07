# QUICK START - Single Container (Web + n8n)

## Architecture

```
Container (One)
├─ web (Node.js) → Port 3000 (PUBLIC)
└─ n8n           → Port 5678 (INTERNAL ONLY)
    ↓
Supabase (External DB)
```

**Key Point:** Only web is public. n8n runs internally for web to use.

---

## Deploy in 4 Commands (30 min)

### 1. Install OCI CLI (2 min)
```bash
bash -c "$(curl -L https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh)"
oci setup config
```

### 2. Get OCIDs (5 min)

```bash
# Compartment ID
oci iam compartment list

# Ubuntu ARM Image
oci compute image list \
  --operating-system "Canonical Ubuntu" \
  --shape VM.Standard.A1.Flex \
  --region ap-singapore-1 \
  --query 'data[0].id' --raw-output

# Availability Domain
oci iam availability-domain list --query 'data[0].name' --raw-output
```

### 3. Configure (1 min)
```bash
cd /Users/mingfang/Code/n8n-oracle-cloud
cp .env.example .env
nano .env  # Paste OCIDs + Supabase credentials
```

### 4. Deploy (15 min)
```bash
# Make scripts executable
./make-executable.sh

# Create VM
./scripts/setup-oci.sh

# Wait for boot
sleep 30

# Deploy
./scripts/deploy.sh
```

---

## Test

```bash
# Get VM IP
cat .vm-ip

# Test web
curl http://YOUR_VM_IP:3000

# Or open in browser
open http://YOUR_VM_IP:3000
```

---

## Your Web App Setup

### Required Structure

```
web/
├── package.json   # npm dependencies
└── index.js       # Entry point (port 3000)
```

### Example index.js

```javascript
const express = require('express');
const app = express();

// Health check (required)
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

// Call n8n internally
app.post('/api/workflow', async (req, res) => {
  const response = await fetch('http://localhost:5678/webhook/test', {
    method: 'POST',
    body: JSON.stringify(req.body)
  });
  const data = await response.json();
  res.json(data);
});

app.listen(3000, '0.0.0.0', () => {
  console.log('Web running on port 3000');
});
```

---

## How Web Calls n8n

**Inside your web app:**
```javascript
// n8n is at localhost:5678 (same container)
const N8N_URL = 'http://localhost:5678';

// Trigger workflow
await fetch(`${N8N_URL}/webhook/your-workflow-id`, {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({ data: 'test' })
});
```

**From outside:** n8n is NOT accessible. Only web is public.

---

## Access n8n UI (Optional)

n8n UI is internal. To configure workflows:

**SSH Tunnel:**
```bash
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)
```
Then visit: http://localhost:5678

---

## Common Tasks

**View logs:**
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose logs -f'
```

**Restart:**
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose restart'
```

**Update code:**
```bash
# Edit web/ folder locally
./scripts/deploy.sh  # Redeploys
```

**Setup HTTPS:**
```bash
# Point domain A record to VM IP first
./scripts/setup-ssl.sh yourdomain.com your@email.com
```

---

## Validation Checklist

- [ ] VM created: `cat .vm-ip` shows IP
- [ ] Can SSH: `ssh ubuntu@$(cat .vm-ip)`
- [ ] Container running: `docker ps` (shows 1 container)
- [ ] Web accessible: `curl http://VM_IP:3000`
- [ ] n8n internal: `docker exec web-n8n-app curl http://localhost:5678`

---

## Environment Variables

```bash
# .env file
COMPARTMENT_OCID=...          # For VM creation
AVAILABILITY_DOMAIN=...       # For VM creation
UBUNTU_IMAGE_OCID=...         # For VM creation

SUPABASE_URL=...              # Your Supabase project
SUPABASE_ANON_KEY=...         # Used by web
SUPABASE_SERVICE_KEY=...      # Used by web + n8n

N8N_BASIC_AUTH_PASSWORD=...   # Protect n8n UI
```

---

## What Gets Deployed

**Single Docker container runs:**
1. Supervisor (process manager)
2. n8n process (port 5678)
3. Your web app (port 3000)

**Exposed to internet:**
- Port 3000 only

**Internal:**
- n8n on port 5678 (localhost)

---

## Cost

$0/month (Oracle Always Free tier)

---

## Next Steps

1. Replace `web/` with your Node.js app
2. Configure n8n workflows (via SSH tunnel)
3. Test web → n8n communication
4. Setup domain + HTTPS

**That's it. Simple, secure, free.**
