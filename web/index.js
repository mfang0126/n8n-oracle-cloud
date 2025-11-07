const express = require('express');
const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Environment variables
const N8N_URL = process.env.N8N_INTERNAL_URL || 'http://localhost:5678';
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_KEY = process.env.SUPABASE_ANON_KEY;

// Health check endpoint (required for Docker)
app.get('/health', (req, res) => {
  res.json({ 
    status: 'ok',
    timestamp: new Date().toISOString(),
    services: {
      web: 'running',
      n8n: N8N_URL
    }
  });
});

// Home route
app.get('/', (req, res) => {
  res.send(`
    <html>
      <head><title>Web + n8n App</title></head>
      <body>
        <h1>Web App is Running!</h1>
        <p>Web: Port 3000 (exposed)</p>
        <p>n8n: Port 5678 (internal only)</p>
        <p>Supabase: ${SUPABASE_URL ? 'Connected' : 'Not configured'}</p>
        <br>
        <a href="/health">Health Check</a>
      </body>
    </html>
  `);
});

// Example: Trigger n8n workflow
app.post('/api/trigger-workflow', async (req, res) => {
  try {
    const response = await fetch(`${N8N_URL}/webhook/example-workflow`, {
      method: 'POST',
      headers: { 
        'Content-Type': 'application/json'
      },
      body: JSON.stringify(req.body)
    });

    if (!response.ok) {
      throw new Error(`n8n responded with ${response.status}`);
    }

    const data = await response.json();
    res.json({ 
      success: true, 
      message: 'Workflow triggered',
      data 
    });
  } catch (error) {
    console.error('Error calling n8n:', error);
    res.status(500).json({ 
      success: false, 
      error: error.message 
    });
  }
});

// Example: Supabase query endpoint
app.get('/api/data', async (req, res) => {
  if (!SUPABASE_URL || !SUPABASE_KEY) {
    return res.status(500).json({ 
      error: 'Supabase not configured' 
    });
  }

  try {
    // Example using fetch (you can use @supabase/supabase-js instead)
    const response = await fetch(`${SUPABASE_URL}/rest/v1/your_table?select=*`, {
      headers: {
        'apikey': SUPABASE_KEY,
        'Authorization': `Bearer ${SUPABASE_KEY}`
      }
    });

    const data = await response.json();
    res.json(data);
  } catch (error) {
    console.error('Error querying Supabase:', error);
    res.status(500).json({ 
      error: error.message 
    });
  }
});

// Start server
app.listen(PORT, '0.0.0.0', () => {
  console.log(`
╔═══════════════════════════════════════╗
║   Web App Started                     ║
╠═══════════════════════════════════════╣
║   Port:        ${PORT}                    ║
║   Environment: ${process.env.NODE_ENV || 'development'}       ║
║   n8n URL:     ${N8N_URL}  ║
║   Supabase:    ${SUPABASE_URL ? 'Connected' : 'Not configured'}      ║
╚═══════════════════════════════════════╝
  `);
});

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM received, shutting down gracefully...');
  process.exit(0);
});
