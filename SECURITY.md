# Security

- Report vulnerabilities privately through GitHub security advisories.
- Wifey is a local CLI and native desktop client for a captive portal. It has
  no server component, no extension, and no Keychain integration.
- Credentials are stored only in `~/.config/wifey/config.txt` (atomic writes,
  mode `0600`; new config directories are created with mode `0700`) after a
  confirmed login. Wifey warns on stderr if the file has group/other permission
  bits. Never commit real credentials or config files.
- Passwords can also arrive through `--password`, `--password-stdin`, or
  `WIFEY_PASSWORD`. `--password` and environment variables can be visible to
  other processes running as the same user; prefer `--password-stdin`, and
  remember that a saved config file is readable by anything running as you.
- Network traffic is plain HTTP only. Wifey rejects HTTPS, non-HTTP schemes,
  URLs with embedded credentials, and redirects to unsafe URLs. The TLS layer
  is fail-closed (`tls.Disabled`), so it cannot silently negotiate TLS with
  Blood's unaudited crypto.
- Login forms must use POST, and credentials are sent only to the same origin
  as the portal page by default. Only opt in to `--allow-cross-origin` when
  you trust the network and the form's destination. Logout links are restricted
  to the same origin.
- A login is considered successful only after an independent connectivity
  probe succeeds. Failed or unconfirmed logins do not overwrite saved
  credentials, and automatically discovered portal URLs are not persisted as
  overrides.
- Wifey only contacts configured probe URLs, the portal page it discovers or
  receives explicitly, a validated form action, and a same-origin logout link.
  Redirects are capped, revalidated at every hop, and never followed for POST.
- The macOS menu bar app uses `SecureField` and the Blood window app masks
  typed password bytes; saved passwords are not displayed. Masking protects
  against shoulder surfing only: use a trusted account and avoid shared
  displays.
- Blood 0.0.28 is pre-alpha software; review the dependency before using Wifey
  on a network you do not control.
