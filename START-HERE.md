# 🚀 START HERE - Use This as Template

**This is your deployment template for Node.js web apps + n8n on Oracle Cloud Free Tier.**

---

## What This Template Does

Deploys a single Docker container running:
- Your Node.js web app (port 3000, public)
- n8n workflow automation (port 5678, internal only)
- Both connect to Supabase

**Cost: $0/month** | **Setup time: 30 minutes**

---

## Step 1: Clone This Template (1 min)

```bash
# Clone or copy this folder for your project
cp -r n8n-oracle-cloud my-new-project
cd my-new-project

# Make scripts executable
chmod +x make-executable.sh
./make-executable.sh
```

---

## Step 2: Add Your Code (5 min)

### Put Your Node.js App in `web/` Folder

```bash
# Remove example app
rm -rf web/*

# Copy your Node.js project
cp -r /path/to/your/nodejs/app/* web/

# OR if starting fresh, create basic structure:
cd web
npm init -y
npm install express @supabase/supabase-js
```

### ✅ Your Web App Must Have:

1. **package.json** - Your dependencies
2. **index.js** (or main entry point)
3. **Listen on port 3000**:
   ```javascript
   app.listen(3000, '0.0.0.0', () => console.log('Running'));
   ```
4. **/health endpoint** (for Docker healthcheck):
   ```javascript
   app.get('/health', (req, res) => res.json({ status: 'ok' }));
   ```

### Example Minimal index.js

```javascript
const express = require('express');
const app = express();

app.use(express.json());

// Required health check
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

// Your routes
app.get('/', (req, res) => {
  res.send('My app is running!');
});

// Call n8n internally
app.post('/api/trigger', async (req, res) => {
  const response = await fetch('http://localhost:5678/webhook/my-workflow', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(req.body)
  });
  const data = await response.json();
  res.json(data);
});

app.listen(3000, '0.0.0.0', () => {
  console.log('Web app running on port 3000');
});
```

---

## Step 3: Configure OCI (10 min)

### Install OCI CLI (One-Time)

```bash
bash -c "$(curl -L https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh)"

# Configure with your Oracle Cloud credentials
oci setup config
```

**You'll need:**
- Tenancy OCID (OCI Console → Profile → Tenancy)
- User OCID (Profile → User Settings)
- Region: `ap-singapore-1`
- API Key (Profile → User Settings → API Keys → Add)

### Get Required OCIDs

Run these commands and save the output:

```bash
# 1. Compartment OCID
oci iam compartment list

# 2. Ubuntu ARM Image OCID for Singapore
oci compute image list \
  --operating-system "Canonical Ubuntu" \
  --shape VM.Standard.A1.Flex \
  --region ap-singapore-1 \
  --query 'data[0].id' --raw-output

# 3. Availability Domain
oci iam availability-domain list \
  --query 'data[0].name' --raw-output
```

---

## Step 4: Configure Project (2 min)

```bash
# Copy environment template
cp .env.example .env

# Edit with your values
nano .env
```

### Fill in `.env`:

```bash
# === OCI Configuration (from Step 3) ===
TENANCY_OCID=ocid1.tenancy.oc1..aaaaaaaa
USER_OCID=ocid1.user.oc1..aaaaaaaa
COMPARTMENT_OCID=ocid1.compartment.oc1..aaaaaaaa
AVAILABILITY_DOMAIN=xxxx:AP-SINGAPORE-1-AD-1
UBUNTU_IMAGE_OCID=ocid1.image.oc1.ap-singapore-1.aaaaaaaa
SSH_PUBLIC_KEY_PATH=~/.ssh/id_rsa.pub
VM_DISPLAY_NAME=my-app-prod

# === Supabase (your external database) ===
SUPABASE_URL=https://xxxxx.supabase.co
SUPABASE_ANON_KEY=your-anon-key
SUPABASE_SERVICE_KEY=your-service-key

# === n8n Security ===
N8N_BASIC_AUTH_USER=admin
N8N_BASIC_AUTH_PASSWORD=change-this-strong-password
```

**Don't have Supabase?** Create free project at https://supabase.com

**Don't have SSH key?** Run: `ssh-keygen -t rsa -b 4096`

---

## Step 5: Deploy to Oracle Cloud (15 min)

### Create VM

```bash
./scripts/setup-oci.sh
```

**What it does:**
- Creates Ubuntu VM in Singapore (4 CPU, 24GB RAM, free tier)
- Opens firewall ports (22, 80, 443, 3000)
- Returns public IP address
- Saves IP to `.vm-ip` file

**Wait:** 30-60 seconds for VM to fully boot

### Deploy Your App

```bash
./scripts/deploy.sh
```

**What it does:**
- Installs Docker on VM
- Copies your code to VM
- Builds Docker image (web + n8n)
- Starts container with supervisor
- Shows container status

**Takes:** 5-10 minutes (first time, pulls images)

---

## Step 6: Test Your Deployment

```bash
# Get your VM IP
cat .vm-ip

# Test web app
curl http://YOUR_VM_IP:3000

# Or open in browser
open http://YOUR_VM_IP:3000
```

**Expected:** Your web app homepage loads

---

## Step 7: Configure n8n Workflows (Optional)

n8n UI is not publicly accessible (internal only). To configure it:

```bash
# Create SSH tunnel from your laptop
ssh -L 5678:localhost:5678 ubuntu@$(cat .vm-ip)

# Keep terminal open, then visit:
open http://localhost:5678
```

**Login:**
- Username: `admin` (from `.env`)
- Password: Your `N8N_BASIC_AUTH_PASSWORD`

**Configure:**
1. Create workflows in n8n UI
2. Add Supabase credentials in workflow nodes
3. Get webhook URLs (e.g., `/webhook/my-workflow`)
4. Call from your web app via `http://localhost:5678/webhook/...`

---

## Step 8: Setup HTTPS (Optional, 10 min)

### Prerequisites:
- Own a domain name
- Point domain's A record to VM IP (from `cat .vm-ip`)
- Wait 5-10 minutes for DNS propagation

### Run SSL Script:

```bash
./scripts/setup-ssl.sh yourdomain.com your@email.com
```

**What it does:**
- Installs Nginx + Certbot
- Gets Let's Encrypt SSL certificate
- Configures HTTPS redirect
- Sets up auto-renewal

**After:** Access at `https://yourdomain.com`

---

## 🎯 Common Commands

### View Logs
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose logs -f'
```

### Restart Services
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose restart'
```

### Update Your Code
```bash
# 1. Edit web/ folder locally
# 2. Run deploy again
./scripts/deploy.sh
```

### SSH to VM
```bash
ssh ubuntu@$(cat .vm-ip)
```

### Check Container Status
```bash
ssh ubuntu@$(cat .vm-ip) 'cd ~/app && docker-compose ps'
```

### Destroy VM (cleanup)
```bash
# Get VM ID
oci compute instance list --compartment-id YOUR_COMPARTMENT_OCID

# Terminate
oci compute instance terminate --instance-id YOUR_VM_ID
```

---

## 📁 Project Structure Reference

```
my-new-project/
├── web/                    ← YOUR Node.js app goes here
│   ├── package.json        ← Your dependencies
│   ├── index.js            ← Your code (port 3000, /health endpoint)
│   └── ...                 ← All your app files
│
├── .env                    ← Your configuration (DO NOT COMMIT)
├── .env.example            ← Template (commit this)
│
├── Dockerfile              ← Builds web + n8n (don't touch)
├── docker-compose.yml      ← Container config (don't touch)
├── supervisord.conf        ← Runs both processes (don't touch)
│
└── scripts/
    ├── setup-oci.sh        ← Run once to create VM
    ├── deploy.sh           ← Run to deploy/update
    └── setup-ssl.sh        ← Run for HTTPS (optional)
```

---

## 🔍 Validation Checklist

After deployment, verify:

- [ ] VM created: `cat .vm-ip` shows IP address
- [ ] Can SSH: `ssh ubuntu@$(cat .vm-ip)` connects
- [ ] Container running: SSH and run `docker ps` (shows 1 container)
- [ ] Web accessible: `curl http://VM_IP:3000` returns response
- [ ] Health check: `curl http://VM_IP:3000/health` returns `{"status":"ok"}`
- [ ] n8n internal: `docker exec web-n8n-app curl http://localhost:5678` works
- [ ] Logs clean: `docker-compose logs` shows no errors

---

## 🆘 Troubleshooting

### "Cannot create VM"
- Check you have free tier quota for A1.Flex shape
- Try different availability domain
- Verify all OCIDs in `.env` are correct

### "SSH connection refused"
- Wait 60 seconds after VM creation
- Check security list allows your IP on port 22
- Verify SSH key path in `.env`

### "Container won't start"
```bash
ssh ubuntu@$(cat .vm-ip)
cd ~/app
docker-compose logs
```

### "Web app not accessible"
- Check container is running: `docker ps`
- Check firewall: Port 3000 should be open
- Test internally: `docker exec web-n8n-app curl localhost:3000`

### "Can't call n8n from web"
```bash
# SSH to VM
ssh ubuntu@$(cat .vm-ip)

# Check n8n is running
docker exec web-n8n-app ps aux | grep n8n

# Test n8n from inside container
docker exec web-n8n-app curl http://localhost:5678
```

---

## 📚 Additional Documentation

- **README.md** - Complete guide with all details
- **QUICK-START.md** - Condensed deployment steps
- **ARCHITECTURE.md** - How it works (single container design)
- **CHECKLIST.md** - Detailed deployment checklist
- **web/README.md** - Web app requirements and examples

---

## 💡 Pro Tips

1. **Test locally first:**
   ```bash
   cd web
   npm install
   npm start
   # Test at http://localhost:3000
   ```

2. **Use Git:**
   ```bash
   git init
   git add .
   git commit -m "Initial setup"
   # .gitignore already excludes .env and .vm-ip
   ```

3. **Backup your .env:**
   - Store OCIDs in password manager
   - Don't commit `.env` to Git

4. **Monitor costs:**
   - OCI Always Free tier = $0
   - Check OCI Console → Cost Management monthly

5. **Update regularly:**
   ```bash
   ssh ubuntu@$(cat .vm-ip)
   sudo apt update && sudo apt upgrade -y
   ```

---

## 🎓 What You're Deploying

```
┌──────────────────────────────────────┐
│  OCI VM (Singapore, Free Tier)      │
│                                      │
│  ┌────────────────────────────────┐ │
│  │  Docker Container              │ │
│  │                                │ │
│  │  Supervisor                    │ │
│  │  ├─ web (Node.js)  :3000 🌐    │ │  ← Public
│  │  └─ n8n            :5678 🔒    │ │  ← Internal
│  │                                │ │
│  └────────────────────────────────┘ │
└────────────┬─────────────────────────┘
             │
        Internet (port 3000)
             
             ↓
        Supabase (external DB)
```

**Security:**
- ✅ Web exposed on port 3000 (public API)
- 🔒 n8n on port 5678 (internal only, web calls it via localhost)
- 🔐 Supabase credentials in environment variables

---

## 🚀 You're Ready!

1. ✅ Clone template
2. ✅ Add your web app code to `web/`
3. ✅ Configure `.env`
4. ✅ Run `./scripts/setup-oci.sh`
5. ✅ Run `./scripts/deploy.sh`
6. ✅ Visit `http://YOUR_VM_IP:3000`

**Need help?** Read ARCHITECTURE.md to understand how it works.

**Template ready. Deploy and ship.** 🎯
