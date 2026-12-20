---
name: privacy-check
description: Check an imux change for privacy problems before it merges. Use on every pull request and whenever code touches networking, files, logging, tokens or providers.
---

# Privacy check

imux promises: everything stays on the Mac, no imux server, no account, no analytics.

Search the diff (`git diff main...HEAD`) and report every finding with file and line:

1. **Network:** any new `URLSession`, `URLRequest`, `NWConnection`, WebSocket or third-party
   SDK. Each must belong to a provider the user turned on. No analytics or crash SDKs.
2. **Secrets:** tokens or keys must go through the Keychain helper, never `UserDefaults`,
   files, logs or source. Look for `print(`, `os_log`, `Logger` calls that include tokens,
   emails, file contents or client names.
3. **Files:** reads only inside the app container or folders the user picked (with a
   security-scoped bookmark). No paths like `~/`, `/Users/` or dot folders read directly.
4. **Entitlements:** any change to `Config/imux.entitlements` needs a reason in the PR.
5. **Data leaving the Mac:** anything sent to a provider is the minimum it needs.
6. **Tests:** provider tests mock the network; no test calls a real service.

End with "No privacy issues found" only if all six pass.
