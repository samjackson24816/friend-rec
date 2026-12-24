/// Ordinary websites only: no other ports, bare IP addresses, logins in the link or internal names.
export function publicHost(url: URL): boolean {
  const host = url.hostname.toLowerCase().replace(/\.$/, "");
  return ["http:", "https:"].includes(url.protocol) && !url.port && !url.username && !url.password &&
    host.includes(".") && !host.startsWith("[") && !/^[\d.]+$/.test(host) &&
    !/\.(local|localhost|internal|intranet|lan|home|corp|arpa|test)$/.test(host);
}

/// True for private, local and reserved addresses. Anything it can't read counts as blocked.
export function blockedAddress(address: string): boolean {
  if (address.includes(":")) {
    // Public IPv6 is 2000::/3. Leave out ranges inside it that can wrap an IPv4 address or are reserved.
    const [first, second] = address.toLowerCase().split(":").map((part) => parseInt(part || "0", 16));
    return !(first >= 0x2000 && first <= 0x3fff) || first === 0x2002 || (first === 0x2001 && !(second >= 0x200));
  }
  const parts = address.split(".").map(Number);
  if (parts.length !== 4 || parts.some((n) => !Number.isInteger(n) || n < 0 || n > 255)) return true;
  const [a, b] = parts;
  return a === 0 || a === 10 || a === 127 || a >= 224 ||
    (a === 100 && b >= 64 && b <= 127) || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && (b === 168 || b === 0)) || (a === 198 && (b === 18 || b === 19 || b === 51)) || (a === 203 && b === 0);
}

export function titleFrom(html: string): string | null {
  for (const [tag] of html.matchAll(/<meta\b[^>]*>/gi)) {
    if (/\b(property|name)\s*=\s*["']?og:title\b/i.test(tag)) {
      const content = /\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(tag);
      const value = content?.[1] ?? content?.[2];
      if (value?.trim()) return value;
    }
  }
  return /<title\b[^>]*>([^<]*)<\/title>/i.exec(html)?.[1] ?? null;
}

export function decodeEntities(text: string): string {
  const named: Record<string, string> = {
    amp: "&", lt: "<", gt: ">", quot: '"', apos: "'", nbsp: " ", ndash: "–", mdash: "—",
    lsquo: "‘", rsquo: "’", ldquo: "“", rdquo: "”", hellip: "…", middot: "·",
  };
  return text.replace(/&(#x[\da-f]+|#\d+|\w+);/gi, (whole, code: string) => {
    if (code[0] !== "#") return named[code.toLowerCase()] ?? whole;
    const n = /^#x/i.test(code) ? parseInt(code.slice(2), 16) : parseInt(code.slice(1));
    return n > 0 && n <= 0x10ffff ? String.fromCodePoint(n) : whole;
  });
}
