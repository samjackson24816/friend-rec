import react from "@vitejs/plugin-react";
import { defineConfig, loadEnv } from "vite";

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd());
  if (mode === "production" && !(env.VITE_SUPABASE_URL && env.VITE_SUPABASE_KEY && env.VITE_GOOGLE_CLIENT_ID)) {
    throw new Error("Set VITE_SUPABASE_URL, VITE_SUPABASE_KEY and VITE_GOOGLE_CLIENT_ID to build the real site.");
  }
  return { plugins: [react()] };
});
