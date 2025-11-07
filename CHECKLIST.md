# DEPLOYMENT CHECKLIST

Copy this checklist and check off each step as you complete it.

---

## Prerequisites (One-Time Setup)

### OCI Account Setup
- [ ] Created Oracle Cloud account (https://www.oracle.com/cloud/free/)
- [ ] Verified email
- [ ] Completed identity verification
- [ ] Have access to OCI Console

### Install OCI CLI
- [ ] Run: `bash -c "$(curl -L https://raw.githubusercontent.com/oracle/oci-cli/master/scripts/install/install.sh)"`
- [ ] Run: `oci setup config`
- [ ] Generated API key in OCI Console (Profile → API Keys)
- [ ] Pasted config values when prompted
- [ ] Tested: `oci iam region list` (should show regions)

### Generate SSH Key (if you don't have one)
- [ ] Run: `ssh-keygen -t rsa -b 4096` (press Enter for defaults)
- [ ] Note path: `~/.ssh/id_rsa.pub`

---

## Getting OCIDs (5 minutes)

### 1. Compartment OCID
- [ ] Run: `oci iam compartment list`
- [ ] Copy the `id` value (usually root compartment = tenancy OCID)
- [ ] Paste into `.env`: `COMPARTMENT_OCID=ocid1.compartment...`

### 2. Ubuntu Image OCID
```bash
oci compute image list \
  --operating-system "Canonical Ubuntu" \
  --shape VM.Standard.A1.Flex \
  --region ap-singapore-1 \
  --query 'data[0].id' \
  --raw-output
```
- [ ] Copy the output
- [ ] Paste into `.env`: `UBUNTU_IMAGE_OCID=ocid1.image...`

### 3. Availability Domain
```bash
oci iam availability-domain list --query 'data[0].name' --raw-output
```
- [ ] Copy the output (looks like: `xxxx:AP-SINGAPORE-1-AD-1`)
- [ ] Paste into `.env`: `AVAILABILITY_DOMAIN=xxxx:AP-SINGAPORE-1-AD-1`

### 4. Verify Tenancy and User OCIDs
- [ ] Open OCI Console → Profile (top right)
- [ ] Copy Tenancy OCID → Paste into `.env`: `TENANCY_OCID=...`
- [ ] Go to User Settings → Copy User OCID → Paste into `.env`: `USER_OCID=...`

---

## Project Setup

### 1. Configure Environment
- [ ] Navigate to: `cd /Users/mingfang/Code/n8n-oracle-cloud`
- [ ] Run: `cp .env.example .env`
- [ ] Edit `.env` and fill in all OCIDs from above
- [ ] Set `SSH_PUBLIC_KEY_PATH` (default: `~/.ssh/id_rsa.pub`)
- [ ] Set `VM_DISPLAY_NAME` (e.g., `nextjs-n8n-prod`)
- [ ] Add Supabase credentials (if using)
- [ ] Change `N8N_BASIC_AUTH_PASSWORD` to something secure

### 2. Add Your Next.js Code
- [ ] Copy your Next.js project into `nextjs/` folder
- [ ] Verify `next.config.js` has: `output: 'standalone'`
- [ ] Test build locally: `cd nextjs && npm run build`

### 3. Make Scripts Executable
- [ ] Run: `chmod +x make-executable.sh`
- [ ] Run: `./make-executable.sh`

---

## Deployment (10 minutes)

### Step 1: Create VM
- [ ] Run: `./scripts/setup-oci.sh`
- [ ] Wait 2-5 minutes for VM creation
- [ ] Check output shows: "✅ VM ready!"
- [ ] Verify `.vm-ip` file exists: `cat .vm-ip`
- [ ] Save this IP address: `_______________________`

### Step 2: Wait for Boot
- [ ] Wait 30-60 seconds for VM to fully boot
- [ ] Test SSH: `ssh ubuntu@$(cat .vm-ip)` (type `exit` to leave)

### Step 3: Deploy Apps
- [ ] Run: `./scripts/deploy.sh`
- [ ] Wait 5-10 minutes (installs Docker + builds images)
- [ ] Check output shows: "✅ Deployment complete!"

### Step 4: Verify Deployment
- [ ] Open browser: `http://YOUR_VM_IP:3000` (Next.js)
  - [ ] Page loads successfully
- [ ] Open browser: `http://YOUR_VM_IP:5678` (n8n)
  - [ ] Login page appears
  - [ ] Login works (use credentials from `.env`)

---

## Optional: HTTPS Setup (10 minutes)

### Prerequisites
- [ ] Have a domain name
- [ ] Point domain's A record to VM IP
- [ ] Wait 5-10 minutes for DNS propagation
- [ ] Verify: `dig your-domain.com` returns VM IP

### Setup SSL
- [ ] Run: `./scripts/setup-ssl.sh your-domain.com your@email.com`
- [ ] Wait 2-3 minutes for certificate issuance
- [ ] Check output shows: "✅ HTTPS setup complete!"

### Verify HTTPS
- [ ] Open: `https://your-domain.com` (Next.js)
  - [ ] Shows secure lock icon
  - [ ] Page loads
- [ ] Open: `https://your-domain.com/n8n` (n8n)
  - [ ] Shows secure lock icon
  - [ ] Login page works

---

## Validation & Testing

### Check VM Health
- [ ] SSH to VM: `ssh ubuntu@$(cat .vm-ip)`
- [ ] Check Docker: `docker ps` (shows 2 containers running)
- [ ] Check logs: `cd ~/app && docker-compose logs -f` (no errors)
- [ ] Check disk: `df -h` (should have >150GB free)
- [ ] Exit SSH: `exit`

### Test Next.js
- [ ] Homepage loads
- [ ] API routes work (test `/api/health` or similar)
- [ ] Database connection works (if using Supabase)
- [ ] Images load correctly

### Test n8n
- [ ] Login works
- [ ] Create a test workflow
- [ ] Test webhook: `curl http://YOUR_VM_IP:5678/webhook-test/test`
- [ ] Execute workflow manually

---

## Post-Deployment

### Security
- [ ] Changed n8n password from default
- [ ] Reviewed exposed ports (only 22, 80, 443, 5678)
- [ ] Setup SSH key-only auth (disable password login)
- [ ] Consider adding fail2ban

### Monitoring
- [ ] Setup uptime monitoring (UptimeRobot free tier)
- [ ] Configure alerts for downtime
- [ ] Monitor disk usage weekly

### Backups
- [ ] Document backup strategy for n8n workflows
- [ ] Setup automated DB backups (if using Supabase)

### Documentation
- [ ] Save VM IP in password manager
- [ ] Save OCI credentials securely
- [ ] Document any custom configuration

---

## Common Issues & Fixes

### VM creation fails
- [ ] Check A1.Flex quota in tenancy
- [ ] Try different availability domain
- [ ] Verify all OCIDs are correct

### SSH connection refused
- [ ] Wait 60 seconds after VM creation
- [ ] Check security list allows your IP on port 22
- [ ] Verify SSH key path is correct

### Containers won't start
- [ ] SSH and check: `docker-compose logs`
- [ ] Verify `.env` copied correctly: `cat ~/app/.env`
- [ ] Check Docker running: `docker --version`

### DNS not resolving
- [ ] Wait 10-15 minutes for propagation
- [ ] Check with: `dig your-domain.com`
- [ ] Verify A record points to correct IP

---

## Success Criteria

You're done when:
- [X] Next.js app loads in browser
- [X] n8n login works
- [X] SSL certificate (if setup) shows secure lock
- [X] All containers running (`docker ps`)
- [X] No errors in logs

**Total Time:** 30-45 minutes (first time)  
**Cost:** $0/month

---

## Next Steps

1. Configure n8n workflows
2. Connect Next.js to n8n webhooks
3. Setup domain email forwarding
4. Add CI/CD with GitHub Actions
5. Configure monitoring/alerts

**This VM is your production environment. Treat it like production.**
