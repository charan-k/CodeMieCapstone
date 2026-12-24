# Architecture — Playwright C# Framework Hardening (Batch 1)

- **Jira project:** KAN
- **Epic:** KAN-32
- **Confluence space:** ASCC
- **Branch:** kan-32-architecture
- **Scope (approved gaps):** G-01, G-03, G-06, G-08, G-17

This document defines the architecture and design for the five approved framework hardening stories:
- **KAN-33** — Source Google and DemoQA checkbox URLs from TestSettings instead of hardcoding them
- **KAN-34** — Capture screenshot and trace evidence on test failure in BaseTest teardown
- **KAN-35** — Replace hard waits with condition-based waits in SauceDemoTests
- **KAN-36** — Remove plaintext SauceDemo credentials and require environment variables
- **KAN-37** — Refactor MultiBrowserTests to inherit BaseTest and remove duplicate setup/teardown

Evidence inputs:
- `docs/requirements/01-requirements.md`
- `PlaywrightTests/Base/BaseTest.cs`
- `PlaywrightTests/Configuration/TestSettings.cs`
- `PlaywrightTests/Configuration/TestSettingsLoader.cs`
- `PlaywrightTests/PlaywrightTests.runsettings`
- `PlaywrightTests/Tests/MultiBrowserTests.cs`
- `PlaywrightTests/Tests/SauceDemoTests.cs`
- `PlaywrightTests/Tests/GoogleSearchLocatorTests.cs`
- `PlaywrightTests/Tests/DemoQAElementsTests.cs`

---

## A) Architecture overview

### Current architecture (as-is)
- NUnit tests run Playwright actions.
- `BaseTest` centralizes browser launch and teardown for most tests.
- `MultiBrowserTests` duplicates Playwright lifecycle (its own `_playwright`, `_browser`, `_context`, `_page`, Setup/TearDown, and browser launch logic).
- `SauceDemoTests` uses `WaitForTimeoutAsync(1000)` hard waits.
- Credentials exist in plaintext in `PlaywrightTests/appsettings.json`; loader supports env overrides but does not enforce.
- `.runsettings` defines screenshot/trace/video parameters and results directory, but no framework code consumes these parameters.
- Some tests hardcode URLs (Google, DemoQA checkbox).

### Target architecture (to-be)
- Centralize Playwright lifecycle in `BaseTest` only (no per-test duplication).
- Replace hard waits with element/state-based waits.
- Remove plaintext credentials from `appsettings.json`; enforce env vars **only when SauceDemo tests run**.
- Start tracing when context is created; on failure capture screenshot + trace zip into the results directory; no artifacts on pass.
- Replace URL literals with `Settings.*` values loaded via `BaseTest`.

### Diagram (Mermaid)

```mermaid
flowchart TB
  subgraph Runner["NUnit Runner"]
    MB["MultiBrowserTests"]
    SD["SauceDemoTests"]
    GS["GoogleSearchLocatorTests"]
    DQ["DemoQAElementsTests"]
  end

  subgraph FW["PlaywrightTests framework"]
    BT["BaseTest\n- LaunchBrowser()\n- Cleanup() (evidence on failure)\n- BrowserTestData"]
    TSL["TestSettingsLoader\n- Load()\n- RequireSauceDemoCredentials()"]
    TS["TestSettings\n(appsettings/env)"]
  end

  subgraph PW["Microsoft.Playwright"]
    PWC["Playwright.CreateAsync()"]
    BR["IBrowser"]
    CTX["IBrowserContext\n+ Tracing"]
    PG["IPage\n+ Screenshot"]
  end

  subgraph Out["Artifacts"]
    RD["TestResults/HtmlReports"]
    PNG["*.png (failure only)"]
    ZIP["*.zip trace (failure only)"]
  end

  MB --> BT
  SD --> BT
  GS --> BT
  DQ --> BT

  BT --> TSL --> TS
  BT --> PWC --> BR --> CTX --> PG
  BT --> RD --> PNG
  RD --> ZIP
```

### Diagram (ASCII)
```
+-------------------+      +--------------------------------------+
|     NUnit Runner  |      |     PlaywrightTests framework         |
|-------------------|      |--------------------------------------|
| MultiBrowserTests |----->| BaseTest                               |
| SauceDemoTests    |----->|  - LaunchBrowser()                     |
| Google...Tests    |----->|  - Cleanup() w/ failure evidence       |
| DemoQA...Tests    |----->|  - BrowserTestData                     |
+-------------------+      |        |                               |
                           |        v                               |
                           | TestSettingsLoader -> TestSettings     |
                           +--------------------------------------+
                                        |
                                        v
                           +-------------------------------+
                           | Microsoft.Playwright          |
                           | CreateAsync -> Browser        |
                           | -> Context (Tracing) -> Page  |
                           +-------------------------------+
                                        |
                                        v
                           +-------------------------------+
                           | Artifacts                      |
                           | TestResults/HtmlReports         |
                           |  - screenshot (fail only)       |
                           |  - trace zip (fail only)        |
                           +-------------------------------+
```

---

## B) High-level design

### Components & responsibilities

#### 1) `BaseTest` (`PlaywrightTests/Base/BaseTest.cs`)
- Owns Playwright lifecycle: `_playwright`, `_browser`, `_context`, `_page`.
- Loads `Settings` via `TestSettingsLoader.Load()`.
- Creates the browser context and starts tracing immediately.
- In `[TearDown] Cleanup()`:
  - Detects failure via NUnit outcome.
  - **On failure only**: saves screenshot and trace zip under `TestResults/HtmlReports`.
  - Always closes context/browser and disposes Playwright.

#### 2) `TestSettingsLoader` (`PlaywrightTests/Configuration/TestSettingsLoader.cs`)
- Loads `TestSettings` from `appsettings.json` and optional environment-specific json.
- Supports environment variable overrides using `TESTSETTINGS__` prefix.
- Already overrides SauceDemo credentials from `SAUCEDEMO_USERNAME` / `SAUCEDEMO_PASSWORD` when present.
- Will add `RequireSauceDemoCredentials()` to enforce env vars **when SauceDemo tests run**.

#### 3) Test classes
- `MultiBrowserTests` will inherit `BaseTest`.
- `SauceDemoTests` will replace sleeps with locator/state waits.
- Google and DemoQA tests will use `Settings.*` for URLs.

### Data/control flow
1. Test calls `LaunchBrowser(browserName)`.
2. `LaunchBrowser` loads `Settings`, creates Playwright, launches browser, creates context.
3. Tracing is started on context creation.
4. Test executes.
5. TearDown `Cleanup()`:
   - If failed: save screenshot + trace zip.
   - Always close context + browser and dispose Playwright.

### Configuration approach
- URLs: from `TestSettings` via `Settings.*` (loaded once per test run by `BaseTest`).
- Evidence output location: under `TestResults/HtmlReports` consistent with `.runsettings` and `TestSettings.ReportPath`.
- Credentials: `appsettings.json` contains empty strings; SauceDemo tests require env vars.

### Key design decisions (approved)
- **Failure evidence is always captured on failure only** (no artifacts on pass).
- **URLs in tests use `Settings.*`** rather than hardcoded strings.
- Waits are **element/state-based** (no `NetworkIdle` as replacement strategy).

---

## C) Low-level design (by story)

### KAN-37 — Refactor MultiBrowserTests to inherit BaseTest (G-01 / FR-1)
**Existing file:** `PlaywrightTests/Tests/MultiBrowserTests.cs`

**Changes**
- Change class declaration to `public class MultiBrowserTests : BaseTest`.
- Remove duplicated fields `_playwright`, `_browser`, `_context`, `_page`.
- Remove local `[SetUp]` and local `[TearDown]` methods.
- In `NavigateToGoogle_InMultipleBrowsers`:
  - Call `await LaunchBrowser(browserName);`
  - Navigate using `await _page.GotoAsync(Settings.GoogleBaseUrl);`

**Error handling**
- Unknown browser names continue to throw `ArgumentException` from `BaseTest.LaunchBrowser`.

---

### KAN-35 — Replace hard waits in SauceDemoTests (G-03 / FR-2)
**Existing file:** `PlaywrightTests/Tests/SauceDemoTests.cs`

**Remove**
- All `await _page.WaitForTimeoutAsync(1000)` occurrences.

**Replace with element-based waits**
- `LoginWithDemoCredentials()`:
  - After login submit, wait for `.title` visible and optionally assert text.
- `SelectItemAndAddToCart()`:
  - Before reading first item data, wait for `.inventory_item_name` visible.
- `VerifyItemAndPriceOnCheckout()`:
  - Before reading overview title, wait for `.title` visible.

**Notes**
- Do not introduce `WaitForLoadStateAsync(LoadState.NetworkIdle)` as the replacement.

---

### KAN-36 — Remove plaintext SauceDemo credentials and require env vars (G-06 / FR-3)
**Existing files:**
- `PlaywrightTests/appsettings.json`
- `PlaywrightTests/Configuration/TestSettingsLoader.cs`
- `PlaywrightTests/README.md`

**appsettings.json changes**
- Set `TestSettings:SauceDemoUsername` and `TestSettings:SauceDemoPassword` to empty strings.

**TestSettingsLoader changes**
- Add method:
  - `public static void RequireSauceDemoCredentials()`
- Behavior:
  - Ensure settings are loaded.
  - If username/password are empty, throw `InvalidOperationException` with clear message listing missing env vars.

**SauceDemoTests callsite**
- Call `TestSettingsLoader.RequireSauceDemoCredentials();` early in `SauceDemo_Complete_Checkout_Flow()`.

**README (AC-3.4)**
- Document `SAUCEDEMO_USERNAME` / `SAUCEDEMO_PASSWORD` setup in `PlaywrightTests/README.md`.

---

### KAN-34 — Capture screenshot and trace on failure (G-08 / FR-4)
**Existing file:** `PlaywrightTests/Base/BaseTest.cs`

**LaunchBrowser changes**
- After creating `_context`, call `_context.Tracing.StartAsync(...)` with screenshots + snapshots enabled.

**Cleanup changes**
- Determine NUnit outcome.
- On failure only:
  - Save screenshot: `{resultsDir}/{testName}_{timestamp}.png`
  - Save trace zip: `{resultsDir}/{testName}_{timestamp}.zip`
- Always close context/browser and dispose Playwright.

**Error handling**
- Evidence capture must be best-effort (log errors, do not mask original test failure).

---

### KAN-33 — Source URLs from Settings instead of hardcoding (G-17 / FR-5)
**Existing files:**
- `PlaywrightTests/Tests/GoogleSearchLocatorTests.cs`
- `PlaywrightTests/Tests/DemoQAElementsTests.cs`

**Changes**
- Replace all literal `"https://www.google.com/"` occurrences with `Settings.GoogleBaseUrl`.
- Replace literal `"https://demoqa.com/checkbox"` with `Settings.DemoQACheckboxUrl`.

---

## D) Wireframes (text-only)

### TestResults layout (failure only)
```
TestResults/
  HtmlReports/
    <TestName>_<timestamp>.png
    <TestName>_<timestamp>.zip
```

### Console output (failure)
```
[CHROME] Browser Launched!
Outcome: Failed
Evidence:
  Screenshot -> TestResults/HtmlReports/<test>_<ts>.png
  Trace      -> TestResults/HtmlReports/<test>_<ts>.zip
```

### README snippet to add (PlaywrightTests/README.md)
```
## SauceDemo credentials (required)
Set environment variables:

Windows PowerShell:
  $env:SAUCEDEMO_USERNAME="..."
  $env:SAUCEDEMO_PASSWORD="..."

Linux/macOS:
  export SAUCEDEMO_USERNAME="..."
  export SAUCEDEMO_PASSWORD="..."
```

---

## E) Design risks, assumptions, and open questions

### Risks
- AC-5.1 wording in requirements mentions `TestSettingsLoader.Load().GoogleBaseUrl`. We will implement with `Settings.GoogleBaseUrl` (same config source) as an approved decision; if strict wording compliance is required, adjust test code accordingly.
- Evidence capture IO failures (permissions/paths) could throw in teardown; design requires best-effort logging.

### Assumptions
- All tests that use `Settings.*` call `LaunchBrowser()` before navigating.

### Open questions
- None blocking; implementation can proceed.

---

## F) Traceability table

| Requirement / Gap | Jira story | Design element | File(s) |
|---|---|---|---|
| FR-5 / G-17 | KAN-33 | Replace URL literals with `Settings.*` | `PlaywrightTests/Tests/GoogleSearchLocatorTests.cs`, `PlaywrightTests/Tests/DemoQAElementsTests.cs` |
| FR-4 / G-08 | KAN-34 | Trace start in `LaunchBrowser`; screenshot+trace on failure in `Cleanup` | `PlaywrightTests/Base/BaseTest.cs` |
| FR-2 / G-03 | KAN-35 | Replace hard waits with locator waits | `PlaywrightTests/Tests/SauceDemoTests.cs` |
| FR-3 / G-06 | KAN-36 | Empty creds in appsettings; enforce env vars; README update | `PlaywrightTests/appsettings.json`, `PlaywrightTests/Configuration/TestSettingsLoader.cs`, `PlaywrightTests/README.md` |
| FR-1 / G-01 | KAN-37 | Inherit `BaseTest`, remove duplicated lifecycle | `PlaywrightTests/Tests/MultiBrowserTests.cs` |
