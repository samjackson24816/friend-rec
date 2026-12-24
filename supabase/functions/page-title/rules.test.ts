import { blockedAddress, decodeEntities, publicHost, titleFrom } from "./rules.ts";

const equal = (a: unknown, b: unknown, what: string) => { if (a !== b) throw new Error(`${what}: got ${a}`); };

Deno.test("only ordinary websites", () => {
  for (const url of ["https://example.com/a", "http://sub.example.co.uk"]) equal(publicHost(new URL(url)), true, url);
  for (const url of ["http://localhost", "http://127.0.0.1", "http://2130706433", "http://0x7f.1", "http://[::1]",
    "http://db.internal", "https://example.com:8080", "https://me:pw@example.com", "file:///etc/hosts",
    "http://printer.local", "http://localhost.", "http://db.internal."]) equal(publicHost(new URL(url)), false, url);
});

Deno.test("private addresses are blocked", () => {
  for (const ip of ["10.1.2.3", "127.0.0.1", "169.254.169.254", "172.16.0.1", "172.31.9.9", "192.168.1.1", "100.64.0.1",
    "0.0.0.0", "255.255.255.255", "::1", "::", "fe80::1", "fd00::1", "::ffff:10.0.0.1", "64:ff9b::a00:1", "2002:a00:1::",
    "2001:0:1::", "2001::1", "nonsense"]) equal(blockedAddress(ip), true, ip);
  for (const ip of ["93.184.216.34", "172.32.0.1", "8.8.8.8", "2606:4700::1111", "2001:4860:4860::8888"]) {
    equal(blockedAddress(ip), false, ip);
  }
});

Deno.test("titles", () => {
  equal(titleFrom(`<title>Page</title><meta content="It's" property="og:title">`), "It's", "og first");
  equal(titleFrom("<title data-x>\n Page </title>"), "\n Page ", "plain title");
  equal(titleFrom("<p>none"), null, "none");
  equal(decodeEntities("Tom &amp; Jerry &#8217;s &#x27;x&#x27; &unknown;"), "Tom & Jerry ’s 'x' &unknown;", "entities");
});
