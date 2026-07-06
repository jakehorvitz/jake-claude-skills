#!/bin/bash
# Scroll Hero Site builder
# Usage:
#   ./run.sh extract <video> <outdir>    # Extract frames from video
#   ./run.sh scaffold <name>              # Create Next.js project
#   ./run.sh dev <name>                   # Run dev server

set -e

case "${1:-help}" in
    extract)
        VIDEO="${2:?Usage: ./run.sh extract <video.mp4> <output_dir>}"
        OUTDIR="${3:?Usage: ./run.sh extract <video.mp4> <output_dir>}"
        
        echo "Analyzing video..."
        ffprobe -v error -select_streams v:0 -show_entries stream=nb_frames -of csv=p=0 "$VIDEO"
        
        mkdir -p "$OUTDIR"
        echo "Extracting frames at 24fps..."
        ffmpeg -i "$VIDEO" -vf "fps=24,scale=1920:-1" -q:v 3 "$OUTDIR/frame_%04d.jpg"
        
        FRAME_COUNT=$(ls -1 "$OUTDIR"/frame_*.jpg | wc -l | tr -d ' ')
        echo "Extracted $FRAME_COUNT frames to $OUTDIR/"
        echo "export const FRAME_COUNT = $FRAME_COUNT;" > "$OUTDIR/framecount.ts"
        ;;
    
    scaffold)
        NAME="${2:?Usage: ./run.sh scaffold <project_name>}"
        
        echo "Creating Next.js project: $NAME"
        mkdir -p "$NAME"
        cd "$NAME"
        
        # package.json
        cat > package.json << 'EOF'
{
  "name": "scroll-hero-site",
  "version": "1.0.0",
  "private": true,
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start"
  },
  "dependencies": {
    "next": "^15.0.0",
    "react": "^19.0.0",
    "react-dom": "^19.0.0",
    "framer-motion": "^11.0.0"
  },
  "devDependencies": {
    "@types/node": "^20",
    "@types/react": "^19",
    "typescript": "^5"
  }
}
EOF
        
        # tsconfig.json
        cat > tsconfig.json << 'EOF'
{
  "compilerOptions": {
    "target": "ES2017",
    "lib": ["dom", "dom.iterable", "esnext"],
    "allowJs": true,
    "skipLibCheck": true,
    "strict": true,
    "noEmit": true,
    "esModuleInterop": true,
    "module": "esnext",
    "moduleResolution": "bundler",
    "resolveJsonModule": true,
    "isolatedModules": true,
    "jsx": "preserve",
    "incremental": true,
    "plugins": [{ "name": "next" }],
    "paths": { "@/*": ["./*"] }
  },
  "include": ["next-env.d.ts", "**/*.ts", "**/*.tsx", ".next/types/**/*.ts"],
  "exclude": ["node_modules"]
}
EOF

        # next.config.ts
        cat > next.config.ts << 'EOF'
import type { NextConfig } from 'next'
const nextConfig: NextConfig = {}
export default nextConfig
EOF

        # Create directories
        mkdir -p app/components public/frames
        
        # globals.css
        cat > app/globals.css << 'EOF'
* { box-sizing: border-box; margin: 0; padding: 0; }
body { 
  background: #000; 
  color: #fff; 
  -webkit-font-smoothing: antialiased; 
  overflow-x: hidden; 
}
EOF
        
        # layout.tsx
        cat > app/layout.tsx << 'EOF'
import { Inter, Playfair_Display } from 'next/font/google'
import './globals.css'

const inter = Inter({ subsets: ['latin'], variable: '--font-inter' })
const playfair = Playfair_Display({ subsets: ['latin'], variable: '--font-playfair' })

export const metadata = { title: 'Scroll Hero Site' }

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${inter.variable} ${playfair.variable}`}>
      <body>{children}</body>
    </html>
  )
}
EOF
        
        # page.tsx placeholder
        cat > app/page.tsx << 'EOF'
import ScrollHero from './components/ScrollHero'

export default function Home() {
  return (
    <main style={{ background: '#000' }}>
      <ScrollHero />
      {/* Add FeaturesSection, SpecsSection, ClosingCTA components */}
    </main>
  )
}
EOF

        echo "Scaffold created: $NAME/"
        echo ""
        echo "Next steps:"
        echo "1. Extract frames: ./run.sh extract hero.mp4 $NAME/public/frames"
        echo "2. AI creates ScrollHero.tsx component"
        echo "3. npm install && npm run dev"
        ;;
    
    dev)
        NAME="${2:?Usage: ./run.sh dev <project_name>}"
        cd "$NAME"
        npm install
        npm run dev
        ;;
    
    help|*)
        echo "Scroll Hero Site Builder"
        echo ""
        echo "Commands:"
        echo "  extract <video> <outdir>  Extract frames from video (24fps, 1920px)"
        echo "  scaffold <name>           Create Next.js project with structure"
        echo "  dev <name>                Install deps and run dev server"
        echo ""
        echo "After scaffold, AI creates:"
        echo "  - ScrollHero.tsx (canvas frame-scrubbing)"
        echo "  - FeaturesSection.tsx"
        echo "  - SpecsSection.tsx"
        echo "  - ClosingCTA.tsx"
        ;;
esac
