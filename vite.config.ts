import { defineConfig } from 'vite';

export default defineConfig({
  server: {
    host: '127.0.0.1',
    port: 5173,
    strictPort: true,
  },
  preview: {
    host: '127.0.0.1',
    port: 4173,
    strictPort: true,
  },
  build: {
    sourcemap: true,
    // Spark is a large library; a single ~3 MB chunk is expected.
    chunkSizeWarningLimit: 4000,
  },
});
