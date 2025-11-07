# File Structure & Purpose

## Core Files

### Configuration
- **`.env.example`** - Template with all required OCI IDs and app settings. Copy to `.env` and fill in.
- **`docker-compose.yml`** - Defines Next.js + n8n containers. Ready to use, just needs your Next.js code.
- **`.gitignore`** - Excludes sensitive files (.env, .vm-ip) and build artifacts.

### Documentation
- **`README.md`** - Complete guide with prerequisites, troubleshooting, cost breakdown.
- **`QUICK-START.md`** - 15-minute deployment walkthrough with exact commands.
- **`THIS FILE`** - Explains what each file does.

### Scripts (in `scripts/` folder)
- **`setup-oci.sh`** - Creates VM in OCI Singapore using OCI CLI. Saves IP to `.vm-ip`.
- **`deploy.sh`** - Installs Docker on VM, copies code, runs docker-compose up.
- **`setup-ssl.sh`** - Installs Nginx + Let's Encrypt for HTTPS (optional).

### Next.js Folder
- **`nextjs/Dockerfile`** - Production-ready Next.js container (multi-stage build).
- **`nextjs/README.md`** - Instructions on what to put in this folder (your actual Next.js app).

---

## What Each Script Does Logically

### setup-oci.sh (Creates VM)
1. Load `.env` config
2. Check if VM already exists (by name)
3. If not, create Ubuntu ARM VM with OCI CLI
4. Wait for "RUNNING" state
5. Get public IP from VM
6. Save IP to `.vm-ip` file
7. Open firewall ports (22, 80, 443, 5678)

**Output:** VM IP address, ready to SSH

---

### deploy.sh (Deploys Apps)
1. Read VM IP from `.vm-ip`
2. Test SSH connection
3. Check if Docker installed
   - If not: Install Docker + Docker Compose
4. Create `~/app` directory on VM
5. Copy all project files via rsync
6. Update `.env` with VM IP (for webhooks/URLs)
7. Run `docker-compose build && up -d`
8. Wait 30 seconds
9. Show container status

**Output:** Apps running at http://VM_IP:3000 (Next.js) and :5678 (n8n)

---

### setup-ssl.sh (HTTPS Setup)
1. Check DNS points to VM IP
2. Install Nginx + Certbot
3. Configure Nginx as reverse proxy
   - `/` → Next.js (port 3000)
   - `/n8n` → n8n (port 5678)
4. Get Let's Encrypt certificate
5. Enable HTTPS redirect
6. Setup auto-renewal (cron)

**Output:** https://yourdomain.com (Next.js) and /n8n (n8n)

---

## How They Work Together

```
Local Machine          →  OCI CLI API  →  VM in Singapore
───────────────            ──────────      ───────────────

1. Fill .env with OCIDs
   ↓
2. Run setup-oci.sh
   └─→ OCI CLI creates VM
       └─→ Returns IP (saved to .vm-ip)

3. Wait 30s for boot
   ↓
4. Run deploy.sh
   └─→ SSH to VM
       ├─→ Install Docker
       ├─→ Copy code
       └─→ docker-compose up
           └─→ Next.js + n8n running

5. (Optional) Point domain to IP
   ↓
6. Run setup-ssl.sh
   └─→ SSH to VM
       ├─→ Install Nginx
       ├─→ Get SSL cert
       └─→ Configure reverse proxy
```

---

## Environment Variables Flow

**.env (local)** → Copied to VM → **Used by docker-compose**

Key variables:
- `COMPARTMENT_OCID`, `IMAGE_OCID`, etc. → Used by `setup-oci.sh`
- `SUPABASE_URL`, `N8N_WEBHOOK_URL`, etc. → Used by containers
- Script auto-updates URLs with VM IP before deploying

---

## Using as Template

**For new projects:**
1. Copy entire `n8n-oracle-cloud/` folder
2. Replace `nextjs/` with your actual Next.js app
3. Update `docker-compose.yml` if you have more services
4. Run `setup-oci.sh` → `deploy.sh`

**Zero code changes needed** - just swap your Next.js code in.

---

## Key Design Decisions

**Why OCI CLI instead of Terraform?**
→ Simpler for MVP. One-time 2-min config vs 20-min Terraform setup.

**Why rsync instead of git clone?**
→ Faster, works without git repo, includes .env automatically.

**Why Nginx for SSL instead of Caddy?**
→ More familiar, better docs, certbot is standard.

**Why docker-compose instead of Kubernetes?**
→ This is a single VM. Docker Compose is perfect for this scale.

**Why separate scripts instead of one?**
→ Each step can be run independently. Easier to debug/retry.

---

## File Sizes

All scripts are <100 lines. Total project: ~500 lines of config/docs.
**Simple, focused, works.**
