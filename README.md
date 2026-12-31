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
   username field, and password field. Comments, scripts, and quoted attribute
   values are handled safely, and entities are decoded.
4. **Submit** every form field with your username and password using POST.
   GET forms, HTTPS URLs, URLs with embedded credentials, and cross-origin
   form actions are rejected by default. Pass `--allow-cross-origin` only if
   you trust the network and the form really posts to another origin.
5. **Confirm** with the connectivity probe before reporting **Connected**.
   Credentials are saved only after a confirmed login.

Pass `--portal <login page URL>` if automatic discovery does not work on your
network. Wifey never saves an automatically discovered portal URL as an
override; it keeps the portal you explicitly configured.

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
printf '%s\n' "$PASSWORD" | ./blood/dist/wifey login --user <username> --password-stdin
./blood/dist/wifey status
./blood/dist/wifey watch --interval 300 --user <username> --password-stdin
./blood/dist/wifey logout
./blood/dist/wifey config
./blood/dist/wifey config --clear
```

Flags: `--user`, `--password`, `--password-stdin`, `--portal <URL>`,
`--probe <URL>`, `--allow-cross-origin`, `--no-save`, `--interval <seconds>`,
`--auto`, `--no-auto`, and `--clear` (with `config`). Options are validated
per command; unknown,
duplicate, or misplaced options are errors. `--password` exposes the password
in shell history and process listings, so prefer `--password-stdin`, the
`WIFEY_PASSWORD` environment variable, or a previously saved config.
Environment variables `WIFEY_USERNAME` and `WIFEY_PASSWORD` are also read.

The config file is fixed at `~/.config/wifey/config.txt`. It is written
atomically with mode `0600`; Wifey warns if the file is accessible to other
users. Version 2 config values are percent-escaped so passwords can contain
newlines, `%`, `#`, spaces, and `=`; legacy unescaped config files still load.
`watch` retries failed logins with exponential backoff up to the larger of the
interval and one hour.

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

- **Connect** logs in with the given details and saves them on success. If you
  are already online, it reports that and does not overwrite saved credentials.
- **Log out** ends the portal session. When no portal URL is known, it tries
  to discover one while offline; pass `--portal` if you are already online.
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
  portal_tests.blood    portal parser/URL unit tests
  main_tests.blood      config and CLI flag unit tests
  gui_tests.blood       password masking unit tests
  package.blood         deps (http, tls), entry
menubar/                macOS menu bar shell (SwiftUI/AppKit) over the CLI
packages/mock-portal/   local fake captive portal (Bun) for demos
```

## Security notes

- Credentials are saved only after a confirmed login and never when
  `--no-save` is passed. The config file is written atomically with mode
  `0600`; new config directories are created with mode `0700`.
- The portal and probes use plain HTTP only. Wifey rejects HTTPS, URLs with
  embedded credentials, and non-HTTP schemes. Blood's TLS backend is disabled
  (`tls.Disabled`), not merely unused, so a redirect cannot silently switch to
  unaudited TLS.
- If you are already online, `login` reports that and does not overwrite saved
  credentials because no login was attempted.
- Login forms must use POST. Credentials are sent only to the same origin as
  the portal page unless you explicitly opt in with `--allow-cross-origin`.
  Logout links are followed only on the same origin.
- A login is reported as connected only after the connectivity probe confirms
  internet access; a portal error page is not treated as success. Failed
  logins do not overwrite saved credentials.
- Wifey only contacts the probe URLs, the portal page it discovers or that you
  pass in, its same-origin form action, and a same-origin logout link. HTTP
  redirects are capped and revalidated at every hop.
- Use Wifey only with your own IIIT Kottayam account.

## License

MIT. See [LICENSE](LICENSE).
