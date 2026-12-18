import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  server: {
    port: 3000,
    proxy: {
      '/api': {
        target: 'http://localhost:5063',
        changeOrigin: true,
        secure: false
      },
      '/kids-media': {
        target: 'http://localhost:5063',
        changeOrigin: true,
        secure: false
      },
      '/media': {
        target: 'http://localhost:5063',
        changeOrigin: true,
        secure: false
      },
      '/hubs': {
        target: 'http://localhost:5063',
        changeOrigin: true,
        ws: true,
        secure: false
      }
    }
  }
});
