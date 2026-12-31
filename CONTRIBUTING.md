# Contributing

1. Fork the repo and create a branch.
2. Install Blood 0.0.28 (see the README) and put it on `PATH`.
3. Keep portal, config, and CLI logic in `blood/`:
   - `portal.blood` for HTTP, discovery, HTML parsing, login, and logout.
   - `main.blood` for the CLI, config format, and argument validation.
   - `gui.blood` for the desktop shell; keep it thin over the same engine.
   - `../menubar/main.swift` is the macOS UI; it calls the `wifey` CLI and
     decodes the version 2 config, so keep CLI flags and config semantics in
     sync when changing either.
4. Add or update tests in `portal_tests.blood` and `main_tests.blood` for
   parser, URL, config, and flag behavior. Mock-portal changes should be tested
   against the real CLI.
5. Run before opening a pull request:

   ```sh
   cd blood
   blood check
   blood lint
   blood test
   ```

6. If you change the mock portal, Bun is optional but required to run
   `bun run mock-portal -- --port 8787`.
