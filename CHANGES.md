# ✅ UPDATED - Option 2: Single Container, Web Only Exposed

## What Was Changed

### Architecture Updated
- **Before**: Separate Next.js and n8n containers, both exposed
- **After**: Single container with web (Node.js) + n8n, only web exposed

### Files Updated

#### Core Configuration
- ✅ `docker-compose.yml` - Single service, only port 3000 exposed
- ✅ `Dockerfile` - Builds web + n8n in one image
- ✅ `supervisord.conf` - Runs both processes
- ✅ `start.sh` - Alternative startup script
- ✅ `.env.example` - Updated for web + n8n single container

#### Scripts
- ✅ `scripts/setup-oci.sh` - Opens only ports 22, 80, 443, 3000 (no 5678)
- ✅ `scripts/deploy.sh` - Deploys single container
- ✅ `scripts/setup-ssl.sh` - HTTPS for web only (no n8n route)

#### Documentation
- ✅ `README.md` - Updated for single container architecture
- ✅ `QUICK-START.md` - Updated deployment steps
- ✅ `ARCHITECTURE.md` - NEW: Explains Option 2 design
- ✅ `CHECKLIST.md` - Existing deployment checklist

#### Web App
- ✅ `web/` folder created with:
  - `package.json` - Example dependencies
  - `index.js` - Example Node.js app with n8n calls
  - `README.md` - How to structure your app

#### Removed
- ❌ `nextjs/` folder - No longer needed (you're using Node.js, not Next.js)

---

## Your Action Items

### 1. Replace Web Folder
```bash
# Remove example web app
rm -rf web/*

# Copy your Node.js project into web/
cp -r /path/to/your/nodejs/app/* web/

# Ensure it has:
# - package.json
# - index.js (or main entry point)
# - Listens on port 3000
# - Has /health endpoint
```

### 2. Configure Environment
```bash
cp .env.example .env
nano .env

# Fill in:
# - OCI OCIDs (from `oci` commands)
# - Supabase credentials
# - n8n password
```

### 3. Deploy
```bash
./make-executable.sh
./scripts/setup-oci.sh  # Creates VM
sleep 30
./scripts/deploy.sh     # Deploys container
```

---

## Architecture Overview

```
┌─────────────────────────────────┐
│   OCI VM (Singapore Free Tier)  │
│                                  │
│  ┌────────────────────────────┐ │
│  │  Docker Container          │ │
│  │                            │ │
│  │  ┌──────────────────────┐ │ │
│  │  │ Supervisord          │ │ │
│  │  │  ├─ n8n (port 5678)  │ │ │  🔒 Internal
│  │  │  └─ web (port 3000)  │ │ │  ✅ Public
│  │  └──────────────────────┘ │ │
│  └────────────────────────────┘ │
│                                  │
└──────────────┬───────────────────┘
               │
Internet ──────┴──→ Port 3000 only
               
External ──────────→ Supabase
```

---

## Key Points

### Security (Option 2 ✅)
- **Public**: Web on port 3000
- **Internal**: n8n on port 5678 (localhost only)
- Web calls n8n via `http://localhost:5678`

### Communication
```javascript
// In your web app (web/index.js)
const response = await fetch('http://localhost:5678/webhook/your-workflow', {
  method: 'POST',
  body: JSON.stringify({ data: 'test' })
});
```

### n8n UI Access
```bash
# SSH tunnel to access n8n UI
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)
# Then visit http://localhost:5678
```

---

## Files Summary

```
n8n-oracle-cloud/
├── README.md              ✅ Main documentation
├── QUICK-START.md         ✅ 15-minute deployment guide
├── ARCHITECTURE.md        ✅ Option 2 design explained
├── CHECKLIST.md           ✅ Step-by-step checklist
├── .env.example           ✅ Configuration template
├── docker-compose.yml     ✅ Single container (web + n8n)
├── Dockerfile             ✅ Builds web + n8n image
├── supervisord.conf       ✅ Runs both processes
├── start.sh               ✅ Alternative startup
├── .gitignore             ✅ Excludes sensitive files
├── make-executable.sh     ✅ Makes scripts runnable
├── web/                   ✅ YOUR Node.js app goes here
│   ├── package.json       ✅ Example dependencies
│   ├── index.js           ✅ Example app (replace with yours)
│   └── README.md          ✅ Instructions
└── scripts/
    ├── setup-oci.sh       ✅ Creates VM (3 commands)
    ├── deploy.sh          ✅ Deploys container
    └── setup-ssl.sh       ✅ HTTPS setup (optional)
```

---

## Next Steps

1. **Read**: `ARCHITECTURE.md` to understand design
2. **Read**: `QUICK-START.md` for deployment steps
3. **Replace**: `web/` folder with your Node.js app
4. **Configure**: Copy `.env.example` to `.env` and fill in
5. **Deploy**: Run the 3 scripts

---

## Cost

**$0/month** - Oracle Cloud Always Free tier

---

## Support

**If you need to:**
- Change back to expose n8n publicly → Edit `docker-compose.yml` ports
- Use separate containers → Available in git history
- Add more services → Edit `docker-compose.yml` and `supervisord.conf`

**Template is ready. Simple, focused, secure.**
