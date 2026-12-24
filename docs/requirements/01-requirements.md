# Requirements Document — Playwright C# Framework Hardening (Batch 1)

## 1. Overview
This document defines the requirements to remediate five approved gaps in the
PlaywrightTests C# automation framework: duplicate browser setup, hard waits,
plaintext credentials, missing failure evidence capture, and hardcoded URLs.
Source: approved gap analysis pasted by the requester, approved by **charan**,
covering gap IDs **G-01, G-03, G-06, G-08, G-17**. Gaps G-12, G-14, G-15 are
explicitly deferred and are out of scope for this document.

## 2. Current State (with file evidence)

- **G-01 — Duplicate browser setup**
  `PlaywrightTests/Tests/MultiBrowserTests.cs` does not inherit
  `PlaywrightTests/Base/BaseTest.cs`. It declares its own `_playwright`,
  `_browser`, `_context`, `_page` fields, its own `[SetUp]`/`[TearDown]`
  methods, and its own `BrowserTestData`, duplicating logic already present
  in `BaseTest.LaunchBrowser(string)` and `BaseTest.Cleanup()`.

- **G-03 — Hard waits**
  `PlaywrightTests/Tests/SauceDemoTests.cs` calls
  `await _page.WaitForTimeoutAsync(1000)` in three places:
  `LoginWithDemoCredentials()`, `SelectItemAndAddToCart()`, and
  `VerifyItemAndPriceOnCheckout()`.

- **G-06 — Credentials in source control**
  `PlaywrightTests/appsettings.json` stores `SauceDemoUsername: "standard_user"`
  and `SauceDemoPassword: "secret_sauce"` in plaintext.
  `PlaywrightTests/Configuration/TestSettingsLoader.cs` already overrides these
  two fields from environment variables `SAUCEDEMO_USERNAME` /
  `SAUCEDEMO_PASSWORD` **when present**, but there is no enforcement — if the
  env vars are absent, the plaintext fallback from `appsettings.json` is used
  silently.

- **G-08 — No failure evidence captured**
  `PlaywrightTests/PlaywrightTests.runsettings` defines `screenshot`,
  `trace`, and `video` `TestRunParameters`, but no code in
  `PlaywrightTests/Base/BaseTest.cs` reads them or calls
  `IPage.ScreenshotAsync`, `ITracing.StartAsync`, or `ITracing.StopAsync`.
  `BaseTest.Cleanup()` only closes the browser and disposes Playwright.

- **G-17 — Hardcoded URLs**
  `PlaywrightTests/Tests/GoogleSearchLocatorTests.cs` uses
  `TestSettingsLoader.Load().GoogleBaseUrl` for the first navigation, but
  hardcodes `"https://www.google.com/"` three more times for "go back to
  Google" steps. `PlaywrightTests/Tests/DemoQAElementsTests.cs` hardcodes
  `"https://demoqa.com/checkbox"` in `DemoQA_CheckBox_Complete`, even though
  `PlaywrightTests/Configuration/TestSettings.cs` and
  `PlaywrightTests/appsettings.json` already define `DemoQACheckboxUrl`.

## 3. Scope

**In scope:**
- Refactor `MultiBrowserTests` to inherit `BaseTest` (G-01).
- Remove all `WaitForTimeoutAsync` hard waits in `SauceDemoTests` (G-03).
- Remove plaintext SauceDemo credentials from `appsettings.json` and enforce
  required environment variables (G-06).
- Capture a screenshot and a Playwright trace on test failure in
  `BaseTest.Cleanup()` (G-08).
- Replace remaining hardcoded URLs in `GoogleSearchLocatorTests` and
  `DemoQAElementsTests` with `TestSettings` values (G-17).

**Out of scope (deferred):**
- G-12 CI pipeline changes.
- G-14 and G-15 README fixes (except the minimal README note on required
  env vars needed to satisfy G-06's acceptance criteria).
- Any gap not in {G-01, G-03, G-06, G-08, G-17}.

## 4. Functional Requirements

- **FR-1 (G-01):** `MultiBrowserTests` must inherit `BaseTest`, use the
  inherited `LaunchBrowser(string)` method, and must not redeclare browser
  fields, setup, or teardown logic.
- **FR-2 (G-03):** `SauceDemoTests` must replace every
  `WaitForTimeoutAsync(1000)` call with a condition-based wait (locator
  visibility wait or URL wait) tied to the actual page state being awaited.
- **FR-3 (G-06):** `appsettings.json` must not contain real SauceDemo
  credential values. `TestSettingsLoader.Load()` must fail fast with a clear
  error if `SAUCEDEMO_USERNAME` or `SAUCEDEMO_PASSWORD` is not set when a
  SauceDemo test needs them.
- **FR-4 (G-08):** `BaseTest` must start Playwright tracing when a browser
  context is created, and on `[TearDown]` must capture a screenshot and stop
  (saving) the trace if the test failed, writing both to the configured
  results directory.
- **FR-5 (G-17):** `GoogleSearchLocatorTests` and `DemoQAElementsTests` must
  source all navigation URLs from `TestSettings` (`GoogleBaseUrl`,
  `DemoQACheckboxUrl`) with no hardcoded literal URLs remaining in either
  file.

## 5. Non-Functional Requirements

- **NFR-1 Determinism:** No test may rely on a fixed-duration sleep to
  synchronize with page state (supports FR-2).
- **NFR-2 Security:** No real secret values may be committed to the
  repository (supports FR-3).
- **NFR-3 Maintainability:** Browser lifecycle code must exist in exactly
  one place (`BaseTest`) (supports FR-1).
- **NFR-4 Observability:** Every failing automated test run must leave a
  screenshot and a trace artifact for diagnosis, without bloating storage on
  passing runs (supports FR-4).
- **NFR-5 Configurability:** Environment-specific URLs must be changeable via
  configuration only, without code edits (supports FR-5).
- **NFR-6 Non-regression:** All currently passing tests
  (`SauceDemo_Complete_Checkout_Flow`, `NavigateToGoogle_InMultipleBrowsers`,
  `SearchGoogle_UsingDifferentLocators`, `DemoQA_CheckBox_Complete`, etc.)
  must continue to pass after these changes.

## 6. Acceptance Criteria (Given/When/Then)

- **AC-1.1 (FR-1):** Given `MultiBrowserTests.cs`, when inspected, then the
  class declaration is `MultiBrowserTests : BaseTest` and contains no private
  `_playwright`/`_browser`/`_context`/`_page` fields.
- **AC-1.2 (FR-1):** Given `MultiBrowserTests.cs`, when inspected, then it
  contains no local `[SetUp]`, `[TearDown]`, or `Cleanup()` method.
- **AC-1.3 (FR-1):** Given `NavigateToGoogle_InMultipleBrowsers` runs for
  "chrome", "firefox", "webkit", when executed, then each run calls the
  inherited `LaunchBrowser(browserName)` and the title assertion passes.

- **AC-2.1 (FR-2):** Given `SauceDemoTests.cs`, when inspected, then it
  contains zero occurrences of `WaitForTimeoutAsync`.
- **AC-2.2 (FR-2):** Given `LoginWithDemoCredentials` runs, when login
  completes, then the test waits on the inventory `.title` locator (or URL
  containing "inventory") before asserting, with no fixed delay.
- **AC-2.3 (FR-2):** Given `SelectItemAndAddToCart` runs, when reading the
  first item's name/price, then it waits for `.inventory_item_name` to be
  visible before reading `TextContentAsync`, with no fixed delay.
- **AC-2.4 (FR-2):** Given `VerifyItemAndPriceOnCheckout` runs, when checking
  the overview title, then it waits for `.title` to be visible before
  reading text, with no fixed delay.
- **AC-2.5 (FR-2):** Given the full `SauceDemo_Complete_Checkout_Flow` test,
  when run end to end, then it passes with the same final assertions as
  today.

- **AC-3.1 (FR-3):** Given `appsettings.json`, when inspected, then
  `SauceDemoUsername` and `SauceDemoPassword` are empty strings (no real
  credential values committed).
- **AC-3.2 (FR-3):** Given `SAUCEDEMO_USERNAME`/`SAUCEDEMO_PASSWORD` are
  **not** set, when `TestSettingsLoader.Load()` is invoked by a SauceDemo
  test, then it throws a clear configuration exception naming the missing
  variable(s) instead of silently using a blank/default value.
- **AC-3.3 (FR-3):** Given both env vars are set, when
  `SauceDemo_Complete_Checkout_Flow` runs, then login succeeds using the
  env-var-provided credentials.
- **AC-3.4 (FR-3):** Given the README, when read, then it documents how to
  set `SAUCEDEMO_USERNAME` and `SAUCEDEMO_PASSWORD` locally and in CI.

- **AC-4.1 (FR-4):** Given `BaseTest.LaunchBrowser` creates a context, when
  the context is created, then `_context.Tracing.StartAsync` is called with
  screenshots and snapshots enabled.
- **AC-4.2 (FR-4):** Given a test fails, when `Cleanup()` (TearDown) runs,
  then a `.png` screenshot is written via `_page.ScreenshotAsync` to the
  configured results directory before the browser closes.
- **AC-4.3 (FR-4):** Given a test fails, when `Cleanup()` runs, then
  `_context.Tracing.StopAsync` is called with a path, producing a `.zip`
  trace file in the results directory.
- **AC-4.4 (FR-4):** Given a test passes, when `Cleanup()` runs, then no
  screenshot or trace file is written to disk.
- **AC-4.5 (FR-4):** Given a deliberately failing run, when inspected after
  the run, then a `.png` and a `.zip` file exist under
  `TestResults/HtmlReports`.

- **AC-5.1 (FR-5):** Given `GoogleSearchLocatorTests.cs`, when inspected,
  then it contains zero literal occurrences of `"https://www.google.com"`,
  and all navigations use `TestSettingsLoader.Load().GoogleBaseUrl`.
- **AC-5.2 (FR-5):** Given `DemoQAElementsTests.cs`
  `DemoQA_CheckBox_Complete`, when inspected, then it contains zero literal
  occurrence of `"https://demoqa.com/checkbox"`, and navigation uses
  `Settings.DemoQACheckboxUrl` / `TestSettingsLoader.Load().DemoQACheckboxUrl`.
- **AC-5.3 (FR-5):** Given `GoogleBaseUrl`/`DemoQACheckboxUrl` are changed in
  `appsettings.json`, when the respective tests run, then `_page.Url`
  reflects the new configured value after navigation.
- **AC-5.4 (FR-5):** Given default settings are unchanged, when both tests
  run, then they pass exactly as they do today (no regression).

## 7. Traceability Table

| Requirement | Acceptance Criteria | Gap ID | Evidence File | Jira Keys |
|---|---|---|---|---|
| FR-1 | AC-1.1, AC-1.2, AC-1.3 | G-01 | PlaywrightTests/Tests/MultiBrowserTests.cs, PlaywrightTests/Base/BaseTest.cs | Epic: KAN-32, Story: KAN-37, Sub-tasks: KAN-38, KAN-39, KAN-40 |
| FR-2 | AC-2.1, AC-2.2, AC-2.3, AC-2.4, AC-2.5 | G-03 | PlaywrightTests/Tests/SauceDemoTests.cs | Epic: KAN-32, Story: KAN-35, Sub-tasks: KAN-41, KAN-46, KAN-48 |
| FR-3 | AC-3.1, AC-3.2, AC-3.3, AC-3.4 | G-06 | PlaywrightTests/appsettings.json, PlaywrightTests/Configuration/TestSettingsLoader.cs | Epic: KAN-32, Story: KAN-36, Sub-tasks: KAN-42, KAN-43, KAN-50 |
| FR-4 | AC-4.1, AC-4.2, AC-4.3, AC-4.4, AC-4.5 | G-08 | PlaywrightTests/PlaywrightTests.runsettings, PlaywrightTests/Base/BaseTest.cs | Epic: KAN-32, Story: KAN-34, Sub-tasks: KAN-44, KAN-45, KAN-47, KAN-51 |
| FR-5 | AC-5.1, AC-5.2, AC-5.3, AC-5.4 | G-17 | PlaywrightTests/Tests/GoogleSearchLocatorTests.cs, PlaywrightTests/Tests/DemoQAElementsTests.cs, PlaywrightTests/Configuration/TestSettings.cs, PlaywrightTests/appsettings.json | Epic: KAN-32, Story: KAN-33, Sub-tasks: KAN-49, KAN-52 |

## 8. Assumptions and Risks

**Assumptions:**
- `appsettings.CI.json` is layered on top of `appsettings.json`; clearing
  credentials in `appsettings.json` does not break the CI config, which does
  not currently set credentials either.
- CI/CD already has a mechanism to inject `SAUCEDEMO_USERNAME` /
  `SAUCEDEMO_PASSWORD` as environment variables (not verified in this repo
  slice — flagged as an open question).
- `ITracing` API (`_context.Tracing.StartAsync`/`StopAsync`) is available in
  the installed `Microsoft.Playwright` 1.62.0 package (standard Playwright
  API, not independently verified against package source in this pass).

**Risks:**
- FR-3's "fail fast" behavior could break any other test class relying on
  `TestSettingsLoader.Load()` if they don't need SauceDemo credentials but
  still trigger loading — needs scoping to SauceDemo-only validation.
- FR-2 condition-based waits may need slightly longer timeouts than the
  removed 1000ms sleep in slow CI environments; may require tuning.
- FR-4 adds disk I/O on every test; large suites could accumulate artifacts
  if cleanup/retention isn't addressed (out of scope here, note only).

## 9. Open Questions
- Does the CI pipeline already inject `SAUCEDEMO_USERNAME`/
  `SAUCEDEMO_PASSWORD`, or does this need to be set up as part of a future
  (deferred) G-12 CI task?
- Should the screenshot/trace artifact retention/cleanup policy be defined
  now or deferred?
- Should `MultiBrowserTests`' `BrowserTestData` (browserName + url pairs)
  be kept as-is, or unified with `BaseTest.BrowserTestData` (browserName
  only) as part of the G-01 fix? (Draft above assumes minimal change: keep
  its current test-case shape but remove the duplicated lifecycle code.)
