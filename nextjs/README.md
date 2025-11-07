# Next.js Application

**Replace this folder with your actual Next.js project.**

## What to Put Here

Your complete Next.js app including:
- `package.json`
- `next.config.js`
- `app/` or `pages/` directory
- All your source code

## Required Next.js Config

Make sure your `next.config.js` has standalone output:

```js
/** @type {import('next').NextConfig} */
const nextConfig = {
  output: 'standalone',
  // ... your other config
}

module.exports = nextConfig
```

## Example Structure

```
nextjs/
├── Dockerfile          # Already configured
├── package.json        # Your dependencies
├── next.config.js      # With output: 'standalone'
├── app/                # Your app (App Router)
│   ├── layout.tsx
│   ├── page.tsx
│   └── api/
└── public/             # Static assets
```

## Testing Locally

```bash
# From this directory
docker build -t my-nextjs .
docker run -p 3000:3000 my-nextjs
```

Visit http://localhost:3000
