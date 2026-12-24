import react from "@vitejs/plugin-react";
import { defineConfig, loadEnv } from "vite";

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd());
  if (mode === "production" && !(env.VITE_SUPABASE_URL && env.VITE_SUPABASE_KEY)) {
    throw new Error("Set VITE_SUPABASE_URL and VITE_SUPABASE_KEY to build the real site.");
  }
  return { plugins: [react()] };
});
