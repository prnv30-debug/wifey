# Wifey

Automatic login for the IIIT Kottayam Wi-Fi captive portal, written in
[Blood](https://github.com/anomalyco/blood).

The engine, the `wifey` command-line app, and a small native desktop app live
in `blood/`. A small local mock portal in `packages/mock-portal` (Bun) is used
for tests and demos.

## How it works

Wifey reads the portal's own login page. It does not hardcode any portal form
field names or tokens.

1. **Probe the network** with standard connectivity URLs
   (`generate_204`, Apple hotspot detect, Microsoft connect test).
2. **Find the portal** from a redirect or a login form in the probe response.
3. **Read the form** from the portal HTML: action, method, hidden inputs,
   username field, and password field.
4. **Submit** every form field with your username and password.
5. **Confirm** with the connectivity probe, then report **Connected**.

Pass `--portal <login page URL>` if automatic discovery does not work on your
network.

## Requirements

- Blood 0.0.28 (pre-alpha). Install:

  ```sh
  curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
  sh install.sh
  export PATH="$HOME/.blood/bin:$PATH"
  ```

- macOS 15+ on Apple Silicon with Xcode Command Line Tools (Blood needs Clang).
- Bun, only for the local mock portal.

## Build and test

```sh
cd blood
blood test
blood build wifey.main -o ./dist/wifey
blood build wifey.gui.main -o ./dist/wifey-gui
```

Blood is early pre-alpha: APIs and syntax change between releases. This
project pins `0.0.28` in `package.lock` and uses plain HTTP only.

## CLI

```sh
./blood/dist/wifey login --user <username> --password <password>
./blood/dist/wifey status
./blood/dist/wifey watch --interval 300
./blood/dist/wifey logout
./blood/dist/wifey config
```

Flags: `--user`, `--password`, `--portal <URL>`, `--probe <URL>`,
`--no-save`, `--interval <seconds>`, `--config` is fixed to
`~/.config/wifey/config.txt`. Environment variables `WIFEY_USERNAME` and
`WIFEY_PASSWORD` are also read.

## Desktop app

```sh
./blood/dist/wifey-gui
```

The window has Username and Password fields, **Connect**, **Log out**, a status
line, and an **Auto-login** switch. It uses the same portal engine and the same
config file as the CLI.

- **Connect** logs in with the given details and saves them on success.
- **Log out** ends the portal session.
- **Auto-login** saves the switch state in the config file. While it is on, the
  app checks the network every minute and logs in again when the portal comes
  back.
- A blank Password field uses the saved password. The saved password is not
  shown on screen. Blood has no masked text field yet, so a password you type
  is visible in the field until Connect clears it.

## Try it without campus Wi-Fi

```sh
bun run mock-portal -- --port 8787
```

Then, in another terminal:

```sh
./blood/dist/wifey login \
  --portal http://127.0.0.1:8787/portal \
  --probe http://127.0.0.1:8787/generate_204 \
  --user student01 --password wifey-demo --no-save
./blood/dist/wifey status \
  --portal http://127.0.0.1:8787/portal \
  --probe http://127.0.0.1:8787/generate_204
./blood/dist/wifey logout --portal http://127.0.0.1:8787/portal
```

## Layout

```
blood/                  Blood package (engine, CLI, tests)
  portal.blood          HTTP, portal discovery, HTML form parsing, login/logout
  main.blood            CLI entry and config file helpers
  gui.blood             native desktop app entry (uses pkg/ui)
  portal_tests.blood    unit tests
  package.blood         deps (http, tls), entry
packages/mock-portal/   local fake captive portal (Bun) for demos
```

## Security notes

- Credentials are saved only when you run `login` without `--no-save`, in
  `~/.config/wifey/config.txt`.
- The portal and probes use plain HTTP. Wifey only contacts the probe URLs and
  the portal page it discovers or that you pass in.
- Blood's TLS and crypto are unaudited; this tool does not use HTTPS.
- Use Wifey only with your own IIIT Kottayam account.

## License

MIT. See [LICENSE](LICENSE).
