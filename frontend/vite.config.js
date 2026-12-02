import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';

const backendTarget = process.env.APO2_BACKEND_URL || 'http://127.0.0.1:8080/apo2';

export default defineConfig({
  base: './',
  plugins: [react()],
  build: {
    outDir: '../backend/build/frontend',
    emptyOutDir: true,
  },
  server: {
    host: '127.0.0.1',
    proxy: {
      '/api': {
        target: backendTarget,
        changeOrigin: true,
      },
    },
  },
  test: {
    environment: 'jsdom',
    clearMocks: true,
    restoreMocks: true,
  },
});
