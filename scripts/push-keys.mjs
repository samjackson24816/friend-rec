// Makes the pair of keys that notifications are sent with. Run it from web/:
//   npm run push:keys                 for this computer
//   npm run push:keys -- production   for the real site
// The public key goes to the website. The private one goes in a file Git ignores, for Supabase.
import { generateKeyPairSync } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";

const isProduction = process.argv[2] === "production";
const root = new URL("..", import.meta.url);
const website = new URL(isProduction ? "web/.env.production" : "web/.env.development.local", root);
const server = new URL(isProduction ? "supabase/.env.production.local" : "supabase/functions/.env", root);

const old = existsSync(website) ? readFileSync(website, "utf8") : "";
if (/^VITE_VAPID_PUBLIC_KEY=./m.test(old) || existsSync(server)) {
  // New keys would silence every browser until its owner opens the site again.
  console.error("There are keys already, so nothing was changed.");
  process.exit(1);
}

const { x, y, d } = generateKeyPairSync("ec", { namedCurve: "prime256v1" }).privateKey.export({ format: "jwk" });
const publicKey = Buffer.concat([Buffer.from([4]), Buffer.from(x, "base64url"), Buffer.from(y, "base64url")]).toString("base64url");

writeFileSync(website, `${old.replace(/^VITE_VAPID_PUBLIC_KEY=\n?/m, "")}VITE_VAPID_PUBLIC_KEY=${publicKey}\n`);
writeFileSync(server, `VAPID_PUBLIC_KEY=${publicKey}
VAPID_PRIVATE_KEY=${d}
# How Apple, Google and others can reach whoever runs the site. They see it with every notification.
VAPID_SUBJECT=https://friend-rec.vercel.app
`, { mode: 0o600 });
console.log(`Added the public key to ${website.pathname}\nand the private one to ${server.pathname}`);
