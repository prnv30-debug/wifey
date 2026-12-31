import { startMockPortal } from "./server.ts";

const args = process.argv.slice(2);

function flag(name: string, fallback: string): string {
  const index = args.indexOf(name);
  return index >= 0 && args[index + 1] ? args[index + 1]! : fallback;
}

const port = Number(flag("--port", "8787"));
const username = flag("--user", "student01");
const password = flag("--password", "wifey-demo");

const portal = startMockPortal({ port, username, password });

console.log(`Mock captive portal: ${portal.origin}`);
console.log(`  Login page : ${portal.portalUrl}`);
console.log(`  Username   : ${username}`);
console.log(`  Password   : ${password}`);
console.log("");
console.log("Try the CLI against it:");
console.log(
  `  ./blood/dist/wifey login --portal ${portal.portalUrl} --probe ${portal.origin}/generate_204 --user ${username} --password '${password}' --no-save`,
);
console.log("");
console.log("Press Ctrl+C to stop.");
