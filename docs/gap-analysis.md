# Gap Analysis Report: C# Playwright Test Automation Project

- **Repository:** https://github.com/charan-k/CodeMieCapstone.git
- **Analyzed branch:** master
- **Approval:** APPROVED by charan for gap-analysis
- **Approved enhancements:** G-01, G-03, G-06, G-08, G-17

---

## Section 1: As-Is Summary

### Project structure and tech
- Solution: `PlaywrightTests.slnx`
- Test project: `PlaywrightTests/PlaywrightTests.csproj`
- Target framework: net10.0
- Core packages: Microsoft.Playwright 1.62.0, Microsoft.Playwright.NUnit 1.62.0, NUnit 4.3.2, NUnit3TestAdapter 5.0.0, Microsoft.NET.Test.Sdk 17.14.0
- Build script: `PlaywrightTests/build.ps1` (clean, restore, build, publish)

### Configuration
- Strongly typed settings class: `PlaywrightTests/Configuration/TestSettings.cs`
- `TestSettingsLoader.Load()` (`PlaywrightTests/Configuration/TestSettingsLoader.cs`):
  - Reads `appsettings.json` plus optional `appsettings.{ASPNETCORE_ENVIRONMENT}.json`
  - Supports environment variables with the prefix `TESTSETTINGS__`
  - Overrides SauceDemo credentials with `SAUCEDEMO_USERNAME` and `SAUCEDEMO_PASSWORD`
- `PlaywrightTests/appsettings.json` contains URLs, demo credentials, PII-like test data, and browser settings
- `PlaywrightTests/appsettings.CI.json` only overrides headless, slowmo, browser, and channel

### Execution, browsers, and parallelism
- Browsers: chrome (Chromium with channel), firefox, webkit (`PlaywrightTests/Base/BaseTest.cs`)
- `PlaywrightTests/PlaywrightTests.runsettings`:
  - MaxCpuCount=1 and NumberOfTestWorkers=1, so parallel execution is effectively disabled
  - Defines screenshot, trace, and video parameters, but no code consumes them
- Tests run with `dotnet test`; browsers are installed manually with `playwright.ps1 install`
- No CI workflow files found. Searched: `.github/workflows`. **Not found.**

### Base class and reuse
- `BaseTest` provides `LaunchBrowser(browserName)`, a `[TearDown]` `Cleanup()`, and `BrowserTestData` (chrome, firefox, webkit)
- `MultiBrowserTests` does not inherit `BaseTest` and duplicates the setup, teardown, and launch logic

### Test classes
| Class | Inherits BaseTest | Coverage |
|---|---|---|
| SauceDemoTests | Yes | End-to-end checkout flow. Uses multiple `WaitForTimeoutAsync(1000)` hard waits. |
| GoogleSearchLocatorTests | Yes | Locator styles for Google search, with a cookie consent try/catch. Hardcoded URL `https://www.google.com/`. |
| DemoQAElementsTests | Yes | TextBox, CheckBox, RadioButton, WebTable, Buttons. Hardcoded URL `https://demoqa.com/checkbox`. |
| DemoQALoginLocatorTests | Yes | Locator styles against DemoQA login. Hardcoded credentials and no assertion on the outcome. |
| MultiBrowserTests | No | Launches Google in Chrome, Firefox, and WebKit with duplicated setup and teardown. |

---

## Section 2: Gap Table

| ID | Category | Gap | Evidence | Impact | Suggested Enhancement | Priority | Effort |
|---|---|---|---|---|---|---|---|
| G-01 | Framework Design | Duplicate browser setup; MultiBrowserTests does not use BaseTest. | `Tests/MultiBrowserTests.cs`, `Base/BaseTest.cs` | Higher maintenance cost; changes must be made in several places. | Make MultiBrowserTests inherit BaseTest and use `LaunchBrowser(browserName)`. | High | S |
| G-02 | Framework Design | No Page Object Model. | All classes under `Tests/` | Harder to scale; duplicated locators. | Add minimal page objects for the SauceDemo flow first. | Medium | M |
| G-03 | Locators and Stability | Hard waits (`WaitForTimeoutAsync(1000)`). | `Tests/SauceDemoTests.cs` | Flaky and slower tests. | Replace with condition-based waits and assertions. | High | S |
| G-04 | Locators and Stability | Fragile CSS class selectors. | `Tests/DemoQAElementsTests.cs` | UI changes break tests. | Prefer GetByRole, GetByText, GetByLabel. | Medium | S |
| G-05 | Test Data Management | Hard-coded test data. | `DemoQAElementsTests.cs`, `DemoQALoginLocatorTests.cs`, `SauceDemoTests.cs` | Hard to vary data. | Centralize data in TestSettings or a TestDataFactory. | Medium | S |
| G-06 | Configuration and Secrets | Credentials stored in `appsettings.json`. | `PlaywrightTests/appsettings.json` | Security risk. | Remove credentials; require `SAUCEDEMO_USERNAME` and `SAUCEDEMO_PASSWORD`; document in the README. | High | S |
| G-07 | Configuration | `appsettings.CI.json` copy setting differs from `appsettings.json`. | `PlaywrightTests.csproj`, `appsettings.CI.json` | Possible CI misconfiguration. | Set CopyToOutputDirectory=Always; document `ASPNETCORE_ENVIRONMENT=CI`. | Medium | S |
| G-08 | Reporting and Evidence | Runsettings define screenshot, trace, and video, but no code uses them. | `PlaywrightTests.runsettings`, `BaseTest.cs` | Little debugging evidence on failures. | Capture a screenshot and trace in `[TearDown]` on failure. | High | M |
| G-09 | Reporting and Evidence | Results folder named HtmlReports, but no HTML report is generated. | `PlaywrightTests.runsettings`, `TestSettings.ReportPath` | No readable report. | Generate TRX or NUnit XML; add HTML later. | Medium | S |
| G-10 | Parallel Execution | Parallel execution disabled. | `PlaywrightTests.runsettings` | Slow feedback. | Enable fixture-level parallelism. | Medium | S |
| G-11 | Parallel Execution | Static settings cache without synchronization. | `Configuration/TestSettingsLoader.cs` | Race conditions under parallel runs. | Use `Lazy<TestSettings>` or a lock. | Medium | S |
| G-12 | CI/CD Pipeline | No CI pipeline found. Searched: `.github/workflows`. | Not found | No automated runs. | Add a minimal GitHub Actions workflow. | High | M |
| G-13 | Test Coverage | Locator-demo tests with no outcome assertions. | `Tests/DemoQALoginLocatorTests.cs` | False positives. | Add assertions or tag them as demos. | Medium | S |
| G-14 | Naming and Code Quality | Duplicate README files, one with a space in the name. | `README .md`, `README.md` | Confusion. | Keep only `README.md`. | Low | S |
| G-15 | Documentation | README says .NET 8, but the project targets net10.0. | `README.md`, `PlaywrightTests.csproj` | Onboarding friction. | Update the README. | Medium | S |
| G-16 | Logging and Error Handling | Swallowed exceptions in the cookie consent handling. | `GoogleSearchLocatorTests.cs` | Failures can be masked. | Add a `TryDismissCookieBanner()` helper that returns bool. | Low | S |
| G-17 | Locators and Stability | Hard-coded URLs instead of config. | `GoogleSearchLocatorTests.cs`, `DemoQAElementsTests.cs` | Environment changes need code changes. | Use TestSettings properties. | Medium | S |

---

## Section 3: Recommended Enhancements for This Release

1. **G-08:** Failure screenshot and trace in BaseTest, to diagnose failures faster.
2. **G-03:** Remove hard waits, for more stable and faster tests.
3. **G-01:** Make MultiBrowserTests use BaseTest, to remove duplication.
4. **G-06:** Remove credentials from `appsettings.json`, for security and CI readiness.
5. **G-17:** Replace hard-coded URLs with config values.

### Approved selection
- G-01, G-03, G-06, G-08, G-17
- Approved by: charan
- Deferred: G-14 and G-15 (documentation stage), G-12 (CI pipeline)

---

## Section 4: Assumptions and Open Questions

### Assumptions
- The repository file tree is complete, and no hidden CI configs exist.
- Tests run with `dotnet test` locally and eventually in CI in headless mode.

### Open questions
- Are the locator-demo tests training examples or part of a CI gate?
- Should CI run cross-browser for all tests or only a smoke subset?
- Preferred artifacts: trace only, or trace, screenshot, and video?
- Should settings be controlled by `ASPNETCORE_ENVIRONMENT` or a custom `TEST_ENV` variable?
