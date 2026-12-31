# Security

- Report vulnerabilities privately through GitHub security advisories.
- Wifey only contacts the connectivity probe URLs and the portal page it
  discovers (or the one you pass with `--portal`).
- Credentials are stored locally: Keychain on macOS, `chrome.storage.local`
  in the extension, and a mode-600 file for the CLI.
- Never commit real credentials or config files.
