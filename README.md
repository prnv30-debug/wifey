# Wifey

Automatic login for the IIIT Kottayam Wi-Fi captive portal, written in
[Blood](https://github.com/anomalyco/blood).

The engine, the `wifey` command-line app, and a small native desktop app live
in `blood/`. The desktop app also has a macOS menu bar shell in `menubar/`. A
small local mock portal in `packages/mock-portal` (Bun) is used for tests and
demos.

## Install (macOS, Apple Silicon)

Open Terminal and run:

```sh
curl -fsSL https://github.com/prnv30-debug/wifey/releases/latest/download/install.sh | sh
```

The script downloads the latest release, installs `Wifey.app` in `/Applications`
(or `~/Applications` when needed), and opens it. A Wi-Fi icon appears in the
menu bar next to the system icons. Click it, enter your campus username and
password, and turn on Auto-login.

- No Dock icon and no window stay on screen. The panel closes when you click
  outside it.
- You can also download `Wifey.zip` from the
  [latest release](https://github.com/prnv30-debug/wifey/releases/latest) and
  drag `Wifey.app` to Applications. The app is ad-hoc signed, not notarized by
  Apple. If macOS warns on first open, right-click the app and choose **Open**.
  The installer removes that warning for you. If the download link does not
  work on your network, use the zip link above and install it by hand.
- Settings and the saved password live in `~/.config/wifey/config.txt` with
  owner-only permissions. The password is never shown on screen.
- To uninstall, use **Quit** in the menu bar panel and move `Wifey.app` to the
  Trash.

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
cd ../menubar
./build.sh
```

Blood is early pre-alpha: APIs and syntax change between releases. This
project pins `0.0.28` in `package.lock` and uses plain HTTP only.

To build the release zip (`dist/Wifey.app` and `dist/Wifey.zip`):

```sh
sh packaging/package.sh
```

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
./blood/dist/wifey-menubar
```

The app puts a Wi-Fi icon in the macOS menu bar next to the system icons. It
has no Dock icon and no window on screen. Click the icon to open a compact
panel; the panel closes when you click outside it. The icon is plain Wi-Fi
when online and slashed Wi-Fi when offline or when a portal needs a login.
Every action runs the Blood `wifey` engine binary in the same folder and uses
the same config file as the CLI.

The panel has Username and Password fields, **Connect**, **Log out**, a status
card, and an **Auto-login** switch.

- **Connect** logs in with the given details and saves them on success.
- **Log out** ends the portal session.
- **Auto-login** saves the switch state in the config file. While it is on, the
  app checks the network every minute and logs in again when the portal comes
  back.
- A blank Password field uses the saved password. The saved password is not
  shown on screen. A password you type is hidden.
- **Quit** at the bottom of the panel closes the menu bar app.

The menu bar shell is written in Swift/AppKit because Blood's `ui` package has
no menu bar icon API. The portal engine and all login, status, logout, and
auto-login logic stay in Blood.

### Blood window app

```sh
./blood/dist/wifey-gui
```

This alternative window app opens as a small floating Wi-Fi icon. Click the
icon to open the 340 x 480 panel, and use the minus button to fold it back.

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
