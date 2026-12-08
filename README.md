# iPad Browser

A small SwiftUI browser for iPadOS 27 on Apple Silicon iPads. Open `iPadBrowser.xcodeproj` in Xcode 27, then run the **iPadBrowser** scheme on an iPad simulator. For an iPad, choose your team in **Signing & Capabilities**, select your device, and run. The project uses a static bundle identifier and requires no added entitlements.

## Current build

The browser has address and search entry, back and forward, reload and stop, multiple tabs, private tabs, local bookmarks and history, and Web Inspector in debug builds. SwiftUI's window scene provides the shell for iPad multitasking. Verify window behavior and signing on a device before distribution.

Image blocking is an early preview. The browser waits for the WebKit rule list before creating any tab. The rules block resources WebKit identifies as images, media, fonts, or SVG documents and hide common media elements. The navigation delegate blocks non-HTTP(S) navigation, embedded document responses, and top-level MIME types other than HTML and plain text. Website JavaScript is disabled, so sites that depend on JavaScript can fail or show a reduced page. The browser has no unfiltered toggle.

## Design and known limits

The app calls `ImageFilterEngine.shared.attach(to:)` for each WebKit configuration. `ImageFilterKit` owns the preflight checks and shares a cached compiled rule list across windows. Keeping that dependency local lets the Xcode project build without fetching third-party packages.

WebKit request rules and element hiding cover a subset of visual content. They do not establish zero-leak filtering for arbitrary HTML or CSS. CSS can itself draw content, and element hiding alone is insufficient proof of pre-paint coverage. HTTPS interception, per-image scanning, a certificate trust flow, downloads, PDF viewing, and real classification remain future milestones. Keep the preview out of use cases that require a zero-leak guarantee. Private tabs isolate website storage from regular tabs and omit local history and bookmarks. The app does not persist open tabs across launches.

## Build and verification

GitHub runs one workflow with one job that builds the app and runs an end-to-end UI test on an iPad Pro simulator, on code changes to `main` and by manual dispatch. Pushes currently use the hosted Apple Silicon `xcode-27-xlarge` queue after the standard `xcode-27` queue twice ended before starting Xcode. The XL queue is a billed larger runner. Manual dispatch can select either hosted runner and defaults to `xcode-27`. Set `IPAD_RUNNER_LABELS` to `"xcode-27"` (including the JSON quotes) to restore the standard queue for pushes. To use a pool of isolated Apple Silicon runners, give every eligible Xcode 27 runner the same `ipad-xcode-27` label and set the repository Actions variable `IPAD_RUNNER_LABELS` to `["self-hosted","macOS","ARM64","ipad-xcode-27"]`. GitHub assigns the single pending job to one matching idle runner. Use hosted runners for this public repository unless the self-hosted runners are isolated from personal data and credentials. Job-level concurrency cancels superseded builds, cleans its temporary simulator and build products, skips documentation-only pushes, and stores no build artifacts or caches.

The first workflow-level concurrency group left a run pending after the previous runs had canceled. Concurrency now applies to the simulator job.

The UI test launches the browser, enters a local fixture URL, swipes until a below-the-fold link appears, follows it, and returns with Back. The fixture keeps CI independent of public sites. A simulator pass verifies scroll behavior, while physical iPad testing is needed to assess smoothness and compare against the startup target. Debug Mask follows browser-shell acceptance.

For device acceptance, check navigation, tab isolation, private history exclusion, bookmarks, split view, and cold launch. Exercise image elements, CSS images, inline SVG, data URLs, canvas, frames, and direct image URLs on a controlled fixture. Record actual first-paint behavior and latency on an iPad Pro M4 or newer before reporting coverage or performance.

Update this README with each change that affects capabilities, build setup, limitations, or verification.
