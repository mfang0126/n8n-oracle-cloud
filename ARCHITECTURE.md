# ARCHITECTURE SUMMARY

## What Changed (Option 2 Implementation)

### Before (Option 1 - Separate Containers)
```
Container 1: Next.js (port 3000)
Container 2: n8n (port 5678)
Both exposed publicly
```

### After (Option 2 - Single Container, Web Only Exposed)
```
Single Container:
├─ web (Node.js) → Port 3000 ✅ PUBLIC
└─ n8n           → Port 5678 🔒 INTERNAL
```

---

## Key Points

### 1. Single Container
- **Dockerfile** builds one image with both web and n8n
- **Supervisord** runs both processes inside container
- Simpler, less resource usage

### 2. Security (Option 2)
- **Public**: Port 3000 (web app)
- **Internal**: Port 5678 (n8n) - NOT accessible from internet
- n8n only callable by web app via `localhost:5678`

### 3. Communication
```javascript
// In web app (web/index.js)
const response = await fetch('http://localhost:5678/webhook/test', {
  method: 'POST',
  body: JSON.stringify({ data: 'test' })
});
```

### 4. Firewall Rules
```
Port 22  (SSH)    ✅ Open
Port 80  (HTTP)   ✅ Open (for SSL)
Port 443 (HTTPS)  ✅ Open (for SSL)
Port 3000 (Web)   ✅ Open
Port 5678 (n8n)   ❌ NOT Open (internal only)
```

---

## File Structure

```
n8n-oracle-cloud/
├── Dockerfile              # Builds single image (web + n8n)
├── docker-compose.yml      # Single service, exposes port 3000 only
├── supervisord.conf        # Runs both processes
├── start.sh                # Alternative startup
├── .env.example            # Configuration
├── web/                    # YOUR Node.js app
│   ├── package.json
│   ├── index.js            # Must listen on port 3000
│   └── README.md
└── scripts/
    ├── setup-oci.sh        # Creates VM, opens only port 3000
    ├── deploy.sh           # Deploys single container
    └── setup-ssl.sh        # HTTPS (only for web, port 80/443)
```

---

## How It Works

### Build Process (Dockerfile)
1. Base: Node.js 20 Alpine
2. Install n8n globally (`npm install -g n8n`)
3. Copy web/ code
4. Install web dependencies
5. Configure supervisor to run both

### Runtime (Supervisord)
```
supervisor
├─ n8n start (port 5678, internal)
└─ node web/index.js (port 3000, public)
```

### Deployment Flow
```
Local Machine
    ↓
./scripts/setup-oci.sh
    ↓ (creates VM, opens ports 22, 80, 443, 3000)
OCI VM Created
    ↓
./scripts/deploy.sh
    ↓ (rsync code, docker-compose build, up)
Container Running
    ├─ web listening on 0.0.0.0:3000
    └─ n8n listening on localhost:5678
```

---

## Your Web App Requirements

### Must Have:
1. **package.json** with dependencies
2. **index.js** (or main entry point)
3. Listen on **port 3000** (or `process.env.PORT`)
4. **/health** endpoint for Docker healthcheck

### Example Minimal App:
```javascript
const express = require('express');
const app = express();

app.get('/health', (req, res) => res.json({ status: 'ok' }));
app.get('/', (req, res) => res.send('Hello!'));

app.listen(3000, '0.0.0.0', () => {
  console.log('Running on port 3000');
});
```

---

## n8n Access Patterns

### From Web App (Internal)
```javascript
// Web can call n8n at localhost:5678
fetch('http://localhost:5678/webhook/test')
```

### From Browser (NOT Possible)
```
❌ http://VM_IP:5678  → Connection refused
❌ https://domain.com/n8n → 404 Not Found
```

### To Configure n8n UI (SSH Tunnel)
```bash
# From your local machine
ssh -L 5678:localhost:5678 ubuntu@VM_IP

# Then visit http://localhost:5678 in browser
```

---

## Environment Variables

### For VM Creation (OCI)
```bash
COMPARTMENT_OCID=...
AVAILABILITY_DOMAIN=...
UBUNTU_IMAGE_OCID=...
SSH_PUBLIC_KEY_PATH=~/.ssh/id_rsa.pub
VM_DISPLAY_NAME=web-n8n-app
```

### For Container (docker-compose.yml)
```bash
# Web
PORT=3000
NODE_ENV=production
N8N_INTERNAL_URL=http://localhost:5678

# Supabase (shared)
SUPABASE_URL=...
SUPABASE_ANON_KEY=...
SUPABASE_SERVICE_KEY=...

# n8n
N8N_PORT=5678
N8N_BASIC_AUTH_ACTIVE=true
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=...
```

---

## Use Cases This Solves

### ✅ What Works
- Web app public API (port 3000)
- Web internally triggers n8n workflows
- n8n processes data, writes to Supabase
- Web queries Supabase for results
- Secure: n8n not exposed to internet

### ❌ What Doesn't Work
- External webhooks to n8n (GitHub, Stripe, etc.)
- Direct browser access to n8n UI (need SSH tunnel)
- n8n calling external webhooks that require public IP

### 💡 If You Need External n8n Access
Change docker-compose.yml:
```yaml
ports:
  - "3000:3000"
  - "5678:5678"  # Add this line
```
Then redeploy. (But defeats the purpose of Option 2)

---

## Comparison

| Feature | Option 1 (Both Public) | Option 2 (Web Only) |
|---------|----------------------|-------------------|
| Web accessible | ✅ | ✅ |
| n8n accessible | ✅ Public | 🔒 Internal only |
| External webhooks to n8n | ✅ | ❌ |
| Security | ⚠️ Two attack surfaces | ✅ One surface |
| Simplicity | ⚠️ Two containers | ✅ One container |
| Resource usage | More | Less |

**You chose Option 2 for security and simplicity.**

---

## Quick Reference

**Deploy:**
```bash
./scripts/setup-oci.sh  # Create VM
./scripts/deploy.sh     # Deploy app
```

**Access web:**
```bash
curl http://$(cat .vm-ip):3000
```

**Access n8n (SSH tunnel):**
```bash
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)
# Visit http://localhost:5678
```

**Logs:**
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose logs -f'
```

**Update:**
```bash
# Edit web/ locally
./scripts/deploy.sh
```

---

## Summary

- **One container** runs web + n8n
- **One port exposed** (3000 for web)
- **n8n internal** (localhost:5678)
- **Zero external n8n access** (secure)
- **Simple, focused, works**

Perfect for your use case: "i only use a few public api in n8n but nothing call n8n stuff"
