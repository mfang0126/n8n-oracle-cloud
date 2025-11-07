# Deploy Web + n8n to Oracle Cloud Free Tier

**Single container running Node.js web app + n8n API service. Only web exposed publicly.**

## Architecture

```
Internet → Port 3000 → Container
                        ├─ web (Node.js) :3000 (public)
                        └─ n8n :5678 (internal only)
                            ↓
                        Supabase (external)
```

- **web**: Your Node.js app (exposed on port 3000)
- **n8n**: Workflow automation (runs internally on port 5678)
- **Communication**: web calls n8n via `http://localhost:5678`
- **Security**: n8n NOT accessible from internet, only web app can use it

---

## Quick Start (30 minutes)

### 1. Prerequisites (5 min)

**Install OCI CLI:**
```bash
bash -c "$(curl -L https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh)"
oci setup config
```

**Get OCIDs:**
```bash
# Compartment
oci iam compartment list

# Ubuntu ARM image for Singapore
oci compute image list \
  --operating-system "Canonical Ubuntu" \
  --shape VM.Standard.A1.Flex \
  --region ap-singapore-1 \
  --query 'data[0].id' --raw-output

# Availability domain
oci iam availability-domain list --query 'data[0].name' --raw-output
```

### 2. Configure (2 min)

```bash
cp .env.example .env
nano .env  # Fill in your OCIDs and Supabase credentials
```

### 3. Add Your Code (5 min)

```bash
# Replace web/ folder with your Node.js app
# Make sure it:
# - Has package.json and index.js
# - Listens on port 3000
# - Has /health endpoint
```

### 4. Deploy (15 min)

```bash
chmod +x make-executable.sh
./make-executable.sh

# Create VM
./scripts/setup-oci.sh

# Wait 30 seconds for boot
sleep 30

# Deploy app
./scripts/deploy.sh
```

### 5. Test

Open browser: `http://YOUR_VM_IP:3000`

---

## Project Structure

```
n8n-oracle-cloud/
├── README.md              # This file
├── QUICK-START.md         # Step-by-step guide
├── .env.example           # Configuration template
├── docker-compose.yml     # Single container definition
├── Dockerfile             # Builds web + n8n image
├── supervisord.conf       # Runs both processes
├── start.sh               # Alternative startup script
├── web/                   # Your Node.js web app
│   ├── package.json
│   ├── index.js           # Must listen on port 3000
│   └── README.md
└── scripts/
    ├── setup-oci.sh       # Creates VM
    ├── deploy.sh          # Deploys container
    └── setup-ssl.sh       # HTTPS setup
```

---

## How It Works

### Single Container, Two Processes

The Dockerfile installs both:
1. Your Node.js web app (from `web/` folder)
2. n8n (via npm global install)

Supervisor runs both processes:
- **web** on port 3000 (exposed)
- **n8n** on port 5678 (internal)

### Web → n8n Communication

In your web app (`web/index.js`):

```javascript
const N8N_URL = 'http://localhost:5678';

// Call n8n workflow
const response = await fetch(`${N8N_URL}/webhook/your-workflow`, {
  method: 'POST',
  body: JSON.stringify({ data: 'test' })
});
```

### n8n Configuration

n8n is configured via environment variables in `docker-compose.yml`:
- Connects to Supabase (configure in n8n UI)
- Runs on port 5678 (not exposed)
- Basic auth enabled (for SSH tunnel access)

---

## Accessing n8n UI (Optional)

n8n UI is NOT publicly accessible. To access it:

**Option 1: SSH Tunnel**
```bash
ssh -L 5678:localhost:5678 ubuntu@YOUR_VM_IP
# Then visit http://localhost:5678 in your browser
```

**Option 2: Temporarily expose it**
```bash
ssh ubuntu@YOUR_VM_IP
cd ~/app
# Edit docker-compose.yml to add "5678:5678" port mapping
docker-compose up -d
# Don't forget to remove it after configuration!
```

---

## Environment Variables

**.env configuration:**

```bash
# OCI (for VM creation)
COMPARTMENT_OCID=...
AVAILABILITY_DOMAIN=...
UBUNTU_IMAGE_OCID=...

# Supabase (used by both web and n8n)
SUPABASE_URL=https://xxx.supabase.co
SUPABASE_ANON_KEY=...
SUPABASE_SERVICE_KEY=...

# n8n auth
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=your-password
```

---

## Deployment Commands

```bash
# Create VM
./scripts/setup-oci.sh

# Deploy/Update app
./scripts/deploy.sh

# Setup HTTPS (optional)
./scripts/setup-ssl.sh yourdomain.com your@email.com

# View logs
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose logs -f'

# Restart services
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose restart'

# SSH to VM
ssh ubuntu@$(cat .vm-ip)
```

---

## Supabase Integration

### In Web App

```javascript
import { createClient } from '@supabase/supabase-js';

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_KEY
);

const { data } = await supabase.from('table').select('*');
```

### In n8n

1. SSH tunnel to n8n: `ssh -L 5678:localhost:5678 ubuntu@YOUR_VM_IP`
2. Open http://localhost:5678
3. Add Supabase credentials in workflow nodes
4. n8n automatically uses `SUPABASE_URL` env var

---

## Security

**What's Public:**
- Port 3000: Web app ✅

**What's Internal:**
- Port 5678: n8n (localhost only) ✅
- Supabase: External service ✅

**Firewall Rules:**
- SSH: Port 22
- HTTP: Port 80 (if using SSL)
- HTTPS: Port 443 (if using SSL)
- Web: Port 3000

**n8n is NOT exposed** - only your web app can access it.

---

## Troubleshooting

### Container won't start
```bash
ssh ubuntu@$(cat .vm-ip)
cd ~/app
docker-compose logs
```

### Web can't reach n8n
Check n8n is running:
```bash
docker exec -it web-n8n-app ps aux | grep n8n
curl http://localhost:5678  # Should return n8n response
```

### Need to access n8n UI
```bash
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)
# Visit http://localhost:5678
```

### Rebuild container
```bash
ssh ubuntu@$(cat .vm-ip)
cd ~/app
docker-compose down
docker-compose build --no-cache
docker-compose up -d
```

---

## Cost

- **VM**: $0 (Always Free - 4 OCPU ARM)
- **Storage**: $0 (200GB included)
- **Bandwidth**: $0 (10TB/month)
- **Total**: $0/month

---

## Next Steps

1. Configure n8n workflows (via SSH tunnel)
2. Connect web app to n8n API
3. Setup HTTPS: `./scripts/setup-ssl.sh yourdomain.com`
4. Add monitoring
5. Configure backups

---

## Template Usage

**For new projects:**
1. Clone this folder
2. Replace `web/` with your Node.js app
3. Update `.env` with credentials
4. Run `setup-oci.sh` → `deploy.sh`

**Simple. Focused. Works.**
