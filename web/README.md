# Web App (Node.js)

**Put your Node.js web application here.**

## Required Structure

```
web/
├── package.json       # Your dependencies
├── index.js          # Main entry point (must listen on port 3000)
└── ... (your code)
```

## Important: Entry Point

Your `index.js` must:
1. Listen on port **3000** (or use `process.env.PORT`)
2. Have a `/health` endpoint for Docker healthcheck

## Example index.js

```javascript
const express = require('express');
const app = express();
const PORT = process.env.PORT || 3000;

app.use(express.json());

// Health check endpoint (required)
app.get('/health', (req, res) => {
  res.json({ status: 'ok' });
});

// Your routes
app.get('/', (req, res) => {
  res.send('Web app is running!');
});

// Example: Call n8n internally
app.post('/api/process', async (req, res) => {
  const n8nUrl = process.env.N8N_INTERNAL_URL || 'http://localhost:5678';
  
  try {
    const response = await fetch(`${n8nUrl}/webhook/your-workflow-id`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(req.body)
    });
    
    const data = await response.json();
    res.json(data);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`Web app listening on port ${PORT}`);
});
```

## Example package.json

```json
{
  "name": "web-app",
  "version": "1.0.0",
  "main": "index.js",
  "scripts": {
    "start": "node index.js"
  },
  "dependencies": {
    "express": "^4.18.0",
    "@supabase/supabase-js": "^2.39.0"
  }
}
```

## Calling n8n from Your Web App

n8n runs internally on `localhost:5678` (not exposed to public).

```javascript
// Use environment variable
const N8N_URL = process.env.N8N_INTERNAL_URL; // http://localhost:5678

// Call n8n webhook
const triggerWorkflow = async (data) => {
  const response = await fetch(`${N8N_URL}/webhook/your-webhook-path`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(data)
  });
  return response.json();
};
```

## Connecting to Supabase

```javascript
import { createClient } from '@supabase/supabase-js';

const supabase = createClient(
  process.env.SUPABASE_URL,
  process.env.SUPABASE_SERVICE_KEY
);

// Use supabase
const { data, error } = await supabase
  .from('your_table')
  .select('*');
```

## Testing Locally

```bash
cd web
npm install
npm start
# Visit http://localhost:3000
```

## Notes

- Web runs on port **3000** (exposed publicly)
- n8n runs on port **5678** (internal only, accessible via localhost)
- Both services run in the **same container**
- Use `N8N_INTERNAL_URL` env var to call n8n
