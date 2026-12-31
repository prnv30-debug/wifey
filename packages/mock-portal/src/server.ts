export interface MockPortalOptions {
  port?: number;
  hostname?: string;
  username?: string;
  password?: string;
}

export interface MockPortal {
  origin: string;
  portalUrl: string;
  probes: string[];
  config: {
    portalUrl: string;
    probes: string[];
    timeoutMs: number;
    verifyAttempts: number;
    verifyDelayMs: number;
  };
  state: () => { loggedIn: boolean; submissions: number; logins: number; logouts: number };
  stop: () => void;
}

/** Starts a small fake captive portal for tests and local demos. */
export function startMockPortal(options: MockPortalOptions = {}): MockPortal {
  const username = options.username ?? "student01";
  const password = options.password ?? "wifey-demo";
  const tokenBytes = new Uint8Array(16);
  crypto.getRandomValues(tokenBytes);
  const token = `t${Array.from(tokenBytes, (b) => b.toString(16).padStart(2, "0")).join("")}`;
  let loggedIn = false;
  let submissions = 0;
  let logins = 0;
  let logouts = 0;

  const formHtml = (message = "") =>
    `<!doctype html><html><body>${message}<form method="post" action="/session">` +
    `<input type="hidden" name="token" value="${token}">` +
    `<label>Roll number <input type="text" name="rollno"></label>` +
    `<label>Password <input type="password" name="passwd"></label>` +
    `<button type="submit">Sign in</button></form></body></html>`;

  const server = Bun.serve({
    port: options.port ?? 0,
    hostname: options.hostname ?? "127.0.0.1",
    async fetch(request) {
      const url = new URL(request.url);
      const { pathname } = url;

      if (pathname === "/generate_204") {
        if (loggedIn) return new Response(null, { status: 204 });
        return new Response(null, { status: 302, headers: { Location: "/portal" } });
      }

      if (pathname === "/hotspot-detect.html" || pathname === "/connecttest.txt") {
        if (loggedIn) {
          return new Response(
            pathname === "/connecttest.txt"
              ? "Microsoft Connect Test"
              : "<html><body>Success</body></html>",
            { headers: { "Content-Type": "text/html" } },
          );
        }
        return new Response(formHtml(), { headers: { "Content-Type": "text/html" } });
      }

      if (pathname === "/portal" || pathname === "/") {
        if (loggedIn) {
          return new Response(
            `<!doctype html><html><body><h1>Connected</h1><a href="/logout">Sign out</a></body></html>`,
            { headers: { "Content-Type": "text/html" } },
          );
        }
        return new Response(formHtml(), { headers: { "Content-Type": "text/html" } });
      }

      if (pathname === "/session" && request.method === "POST") {
        submissions++;
        const form = await request.formData();
        const givenToken = String(form.get("token") ?? "");
        const user = String(form.get("rollno") ?? "");
        const pass = String(form.get("passwd") ?? "");
        if (givenToken === token && user === username && pass === password) {
          loggedIn = true;
          logins++;
          return new Response(
            `<!doctype html><html><body><h1>Connected</h1><a href="/logout">Sign out</a></body></html>`,
            { headers: { "Content-Type": "text/html" } },
          );
        }
        return new Response(formHtml("<p>Login failed</p>"), {
          headers: { "Content-Type": "text/html" },
        });
      }

      if (pathname === "/logout") {
        loggedIn = false;
        logouts++;
        return new Response(
          `<!doctype html><html><body>Signed out. <a href="/portal">Sign in</a></body></html>`,
          { headers: { "Content-Type": "text/html" } },
        );
      }

      if (pathname === "/state") {
        return Response.json({ loggedIn, submissions, logins, logouts });
      }

      return new Response("Not found", { status: 404 });
    },
  });

  const origin = `http://${options.hostname ?? "127.0.0.1"}:${server.port}`;
  const probes = [
    `${origin}/generate_204`,
    `${origin}/hotspot-detect.html`,
    `${origin}/connecttest.txt`,
  ];

  return {
    origin,
    portalUrl: `${origin}/portal`,
    probes,
    config: {
      portalUrl: `${origin}/portal`,
      probes,
      timeoutMs: 2000,
      verifyAttempts: 2,
      verifyDelayMs: 20,
    },
    state: () => ({ loggedIn, submissions, logins, logouts }),
    stop: () => server.stop(true),
  };
}
