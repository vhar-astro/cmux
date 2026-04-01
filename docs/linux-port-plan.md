# Linux Port Plan

Last updated: April 1, 2026

This document is the starting architecture plan for making cmux run on Ubuntu Linux without breaking the existing macOS app.

## Current State

### 1. Frontend

The current frontend is not portable. It is tightly coupled to:

1. `AppKit` windowing and responder-chain behavior
2. `SwiftUI` views backed by AppKit-hosted controls
3. `WKWebView` portal/window management
4. macOS-only platform services such as Sparkle, AppleScript, UserNotifications, and Keychain integration

The most Linux-hostile files are:

1. `/home/user/projects/cmux/Sources/cmuxApp.swift`
2. `/home/user/projects/cmux/Sources/AppDelegate.swift`
3. `/home/user/projects/cmux/Sources/ContentView.swift`
4. `/home/user/projects/cmux/Sources/GhosttyTerminalView.swift`
5. `/home/user/projects/cmux/Sources/Panels/BrowserPanel.swift`
6. `/home/user/projects/cmux/Sources/Panels/BrowserPanelView.swift`
7. `/home/user/projects/cmux/Sources/BrowserWindowPortal.swift`
8. `/home/user/projects/cmux/Sources/TerminalWindowPortal.swift`

This means the Linux frontend must be treated as a new shell, not a direct AppKit port.

### 2. Headless Control Plane

The real local backend currently lives inside the app process, mainly in:

1. `/home/user/projects/cmux/Sources/TerminalController.swift`
2. `/home/user/projects/cmux/Sources/Workspace.swift`
3. `/home/user/projects/cmux/Sources/TabManager.swift`

That is the main architectural blocker for Linux. The socket server, workspace model, and UI state are still intermixed.

### 3. CLI

The bundled CLI already has its own Xcode target, but it still contains Apple-only assumptions:

1. unconditional Darwin-oriented syscall usage
2. `_NSGetExecutablePath`
3. Keychain and LocalAuthentication fallback paths
4. Apple Security random-byte generation

Those are tractable and are the first headless porting target.

### 4. Remote Daemon

The remote daemon already builds on Linux:

1. `/home/user/projects/cmux/daemon/remote/cmd/cmuxd-remote/main.go`
2. `/home/user/projects/cmux/daemon/remote/cmd/cmuxd-remote/cli.go`

`go build ./cmd/cmuxd-remote` succeeds in this environment. This is already the strongest Linux-ready component in the repo.

### 5. Missing Local Daemon Artifact

The reload scripts reference a local `cmuxd` Zig binary, but the `cmuxd/` source tree is not present in this checkout. That means the Linux local-daemon story cannot be fully implemented from this repository snapshot alone.

## Architecture Decision

Use a four-layer split:

1. `cmux-core`
   Portable models, config parsing, session persistence formats, socket protocol, remote bootstrap logic, ID/ref resolution, and platform-neutral workspace graph.

2. `cmux-headlessd`
   A new local control service extracted from the current app-owned backend. This becomes the long-term home for socket control, workspace state, and non-UI automation behavior.

3. `cmux-ui-macos`
   The existing AppKit/WKWebView shell, slimmed down so it renders and forwards UI intent into `cmux-headlessd` or `cmux-core`.

4. `cmux-ui-linux`
   A new Ubuntu-first shell. Recommended stack:
   `GTK4 + libadwaita + WebKitGTK`, with libghostty/terminal integration treated separately from the browser shell.

## Why GTK4/WebKitGTK

For Ubuntu, this is the most realistic native stack because:

1. WebKitGTK is the closest Linux equivalent to the current `WKWebView` browser surface.
2. GTK4/libadwaita matches the target platform better than trying to force AppKit/SwiftUI patterns onto Linux.
3. It keeps Electron/Tauri out of the architecture, which is aligned with cmux’s current positioning.

## Rewrite Strategy

### Stage 0: Stabilize Portable Seams

Extract code that should never have depended on AppKit in the first place:

1. config/session models
2. socket path and password file policy
3. CLI platform wrappers
4. remote-daemon bootstrap helpers

### Stage 1: Extract Headless Backend

Move these responsibilities out of the app process:

1. workspace graph and surface/pane identity
2. socket server and JSON-RPC dispatch
3. session restore/save orchestration
4. SSH bootstrap state machine
5. non-visual browser/terminal command routing

This stage produces `cmux-headlessd`.

### Stage 2: Thin macOS Shell

The existing app should become a rendering shell around extracted state/services:

1. AppKit window/menu glue
2. macOS notifications/update integration
3. Ghostty host view
4. WKWebView host view

### Stage 3: Linux Shell

Build a new shell that talks to the same extracted backend/core:

1. GTK4 window/workspace/sidebar shell
2. WebKitGTK browser panes
3. terminal host integration
4. Linux notifications and keybinding integration

## Immediate Execution Items

The first implementation steps started in this change set are:

1. add CLI platform-compatibility helpers so Linux Swift builds do not hard-fail on Darwin-only APIs
2. extract platform-neutral split/color primitives from UI-owned code
3. preserve the current macOS targets while introducing shared types for future Linux work

## Non-Goals For The First Cut

This first pass does not attempt to:

1. make the full frontend render on Linux
2. replace `WKWebView` with `WebKitGTK` yet
3. extract the entire local backend from `TerminalController`/`Workspace`
4. invent a Linux replacement for the missing local `cmuxd/` source tree

## Success Criteria For The Next Milestone

The next milestone should deliver:

1. a Linux-compilable `cmux-cli`
2. more `Foundation`-only shared model code
3. a concrete extraction plan for `TerminalController` socket/server behavior into a headless target
