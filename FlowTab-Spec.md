# FlowTab — Product & Technical Specification

## Overview

FlowTab is a native macOS menu bar agent that observes your screen, predicts your next likely action, and executes it when you press Tab. Think "Cursor Tab, but for your entire computer."

---

## Core Flow

```
Idle detected (1.5s) → Screenshot (downscale to 1080p)
    → Vision Model: enumerate top 5-10 possible actions (XML)
    → Predictor Model: pick most likely action using action history
    → Display: ghost text overlay (bottom-right) + subtle target highlight
    → User presses Tab → Execute action
```

---

## Architecture

### Tech Stack

- **Language:** Swift
- **Frameworks:** AppKit, CoreGraphics, Cocoa
- **Screen Capture:** `CGWindowListCreateImage` (full active display)
- **Input Simulation:** `CGEvent` API (clicks, keypresses)
- **Input Monitoring:** `CGEvent` tap (global event monitoring for idle detection)
- **Overlay:** `NSWindow` (transparent, non-interactive, high window level)
- **API Client:** `URLSession` against Dedalus Labs API (OpenAI-compatible)

### AI Models (via Dedalus Labs)

| Role | Model | Purpose |
|------|-------|---------|
| **Vision Analyzer** | Small frontier vision model (via `/v1/chat/completions`) | Analyze screenshot, enumerate possible actions |
| **Action Predictor** | `gemini-2.0-flash` | Pick most likely action from candidates using history context |

**API Details:**
- Base URL: `https://api.dedaluslabs.ai`
- Auth: `Authorization: Bearer $DEDALUS_API_KEY`
- Endpoint: `POST /v1/chat/completions` (with image content for vision)
- API key source: Environment variable `DEDALUS_API_KEY`

---

## Idle Detection & Debouncing

### Rules

| Event Type | Resets Idle Timer? |
|---|---|
| Keyboard input | Yes |
| Mouse click (left/right) | Yes |
| Scroll event | Yes |
| Mouse movement | **No** |

### Parameters

- **Idle timeout:** 1.5 seconds
- **Trigger:** After 1.5s of no keyboard/click/scroll activity, capture screenshot and begin analysis pipeline
- **Cancellation:** If user activity resumes during analysis, discard the in-flight API response and reset the idle timer

---

## Screenshot Capture

- Capture the **active display only** (the screen containing the focused window)
- Use `CGWindowListCreateImage` with `kCGWindowListOptionOnScreenOnly`
- **Downscale** to ~1920x1080 before sending to the API (resize maintaining aspect ratio)
- Format: JPEG (quality 0.8) for smaller payload size
- Encode as base64 for the API `image_url` content block

### Multi-Display Behavior

- Only capture and analyze the display containing the currently focused/key window
- Use `NSScreen.main` to identify the active display

---

## Vision Analyzer (Model 1)

### Prompt Structure

The vision model receives:
1. The downscaled screenshot as an image
2. A system prompt instructing it to identify the top 5-10 most contextually relevant interactable actions visible on screen

### Response Format: XML

```xml
<actions>
  <action type="click" x="450" y="320" confidence="0.95">
    Open Safari browser in dock
  </action>
  <action type="double_click" x="120" y="80" confidence="0.8">
    Open "project.txt" file on desktop
  </action>
  <action type="right_click" x="600" y="400" confidence="0.6">
    Context menu on selected file in Finder
  </action>
  <action type="click" x="900" y="50" confidence="0.7">
    Click search bar in Safari
  </action>
</actions>
```

### Action Types

| Action | Description | Execution |
|--------|-------------|-----------|
| `click` | Single left click | `CGEvent` left mouse down + up at (x, y) |
| `double_click` | Double left click | Two rapid `CGEvent` left click pairs at (x, y) |
| `right_click` | Right/secondary click | `CGEvent` right mouse down + up at (x, y) |

**Explicitly excluded (v1):** Typing/text input, scrolling, drag-and-drop, keyboard shortcuts.

For text fields: the model should predict clicking/focusing the field, **not** what to type.

### Targeting

- Actions are identified by **(x, y) pixel coordinates** relative to the captured screenshot
- Coordinates are mapped back to screen coordinates accounting for the downscale ratio
- No validation screenshot or retry mechanism in v1 — coordinates from the analysis screenshot are used directly

---

## Action Predictor (Model 2)

### Purpose

Given the list of possible actions from the vision analyzer AND the user's recent action history, pick the single most likely next action.

### Model

`gemini-2.0-flash` via Dedalus Labs API — chosen for speed (critical path for sub-1s target).

### Input

1. **Candidate actions:** The XML action list from the vision analyzer
2. **Action history:** Weighted recency context (see below)
3. **Current app context:** Name of the frontmost application

### Output

The index/identifier of the single most likely action from the candidate list, plus a one-line rationale.

### Action History: Weighted Recency

- Maintain a rolling buffer of the **last 20 executed actions**
- Each entry contains:
  - Timestamp
  - Action type (click, double_click, right_click)
  - Target description (from the vision model's label)
  - Frontmost application name
  - Screen coordinates
- **Weighting:** Last 5 actions include full detail. Actions 6-15 include action type + target description + app. Actions 16-20 include only app + action type (summarized).
- History is stored **in-memory only** — no persistence across app restarts

---

## Overlay UI

### Prediction Display (Bottom-Right)

- **Style:** Minimal ghost text — small, translucent label
- **Position:** Bottom-right corner of the active screen, ~20px padding from edges
- **Content:** Action description text (e.g., "Click: Open Safari in dock")
- **Appearance:**
  - Semi-transparent dark background with rounded corners
  - Light/white text, system font, ~13pt
  - Subtle "⇥ Tab" hint appended to indicate how to accept
  - Example: `Click: Open Safari  ⇥`
- **Window properties:**
  - `NSWindow` with `level: .floating` (above all normal windows but below alerts)
  - `isOpaque: false`, `backgroundColor: .clear`
  - `ignoresMouseEvents: true` (fully click-through)
  - Not shown in Mission Control or Exposé

### Target Highlight

- A **transparent fullscreen `NSWindow`** at a high window level
- Draws a subtle colored rectangle/border around the predicted action's target coordinates
- **Style:** 2px border, semi-transparent accent color (e.g., blue at 40% opacity), rounded corners
- **Properties:** Same as prediction label — click-through, not in Mission Control
- Sized to roughly encompass the target element (~40x40px minimum bounding box, expandable based on context)

### Lifecycle

- **Appears:** When prediction pipeline completes and a confident action is selected
- **Persists:** Until user activity occurs (accepted or dismissed)
- **Dismissed by:**
  - **Tab key:** Accept and execute the action, overlay disappears
  - **Any other keystroke or mouse click:** Dismiss without executing
- **No auto-timeout** — overlay stays until the user interacts

---

## Hotkey Behavior

### Tab Key Interception

- **Global event tap** (`CGEvent.tapCreate`) monitoring `.keyDown` events
- Tab key (`keyCode == 48`) is **only intercepted when the prediction overlay is currently visible**
- When overlay is NOT visible, Tab passes through to the active application normally
- When overlay IS visible:
  - Tab press → execute the predicted action, hide overlay, consume the event (don't pass through)
  - Any other key/click → dismiss overlay, **pass the event through** to the active app

### Implementation

```
CGEvent tap → check if Tab && overlay.isVisible
  → Yes: suppress event, trigger action execution
  → No: pass event through unchanged
```

---

## Action Execution

1. Prediction accepted (Tab pressed)
2. Hide overlay immediately
3. Map screenshot coordinates back to screen coordinates (apply upscale ratio)
4. Create and post the appropriate `CGEvent`:
   - **Click:** `mouseDown` + `mouseUp` at coordinates
   - **Double-click:** Two click pairs with `clickCount` set
   - **Right-click:** `rightMouseDown` + `rightMouseUp`
5. Log the action to the history buffer
6. Reset idle timer (the executed action counts as activity)
7. **No animation or visual feedback** on execution — keep it instant and minimal

---

## App Lifecycle & Menu Bar

### Menu Bar Agent

- **Type:** `LSUIElement` app (no dock icon, menu bar only)
- **Menu bar icon:** Small monochrome icon (e.g., a tab key glyph or arrow)
- **Menu items:**
  - Status indicator (Active / Paused / Analyzing...)
  - **Toggle:** Enable / Disable FlowTab
  - **Pause** (for privacy — manual pause, stays paused until resumed)
  - **Quit**

### Launch

- Standard macOS app bundle
- Optional: Add to Login Items for launch-at-login

### Permissions

- **On launch:** Check for Screen Recording and Accessibility permissions
- If either is missing: Show an `NSAlert` explaining which permission is needed, with a button to open System Settings → Privacy & Security
- **Do not proceed** with the analysis pipeline until both permissions are granted
- Re-check permissions periodically (in case revoked)

---

## Privacy

- **Manual pause only** — no automatic detection of sensitive content
- User toggles pause from the menu bar when viewing sensitive content
- While paused:
  - No screenshots are captured
  - No API calls are made
  - Overlay is hidden
  - Idle detection continues but does not trigger analysis
  - Menu bar icon changes to indicate paused state (e.g., grayed out)

---

## Error Handling

| Scenario | Behavior |
|----------|----------|
| API call fails (network error) | Silently retry once after 1s. If retry fails, do nothing until next idle trigger. No user-visible error. |
| API returns malformed XML | Discard response, do nothing until next idle trigger. |
| API key missing/invalid | Show persistent menu bar warning + alert on launch. Disable pipeline. |
| Permissions revoked | Detect on next capture attempt, show alert, disable pipeline. |
| Vision model returns 0 actions | No prediction shown. Wait for next idle trigger. |
| Predictor confidence is very low | Still show prediction (v1 — no confidence threshold gating). |
| Screenshot capture fails | Silent no-op, retry on next idle trigger. |

---

## Project Structure

```
FlowTab/
├── FlowTab.xcodeproj
├── FlowTab/
│   ├── App/
│   │   ├── AppDelegate.swift          # App lifecycle, menu bar setup
│   │   ├── FlowTabApp.swift           # @main entry point
│   │   └── Info.plist                 # LSUIElement, permissions descriptions
│   ├── Core/
│   │   ├── IdleDetector.swift         # CGEvent tap, idle timer logic
│   │   ├── ScreenCapture.swift        # Screenshot capture + downscale
│   │   ├── ActionExecutor.swift       # CGEvent-based action execution
│   │   └── PipelineCoordinator.swift  # Orchestrates the full flow
│   ├── AI/
│   │   ├── DedalusClient.swift        # HTTP client for Dedalus API
│   │   ├── VisionAnalyzer.swift       # Prompt + parse for vision model
│   │   ├── ActionPredictor.swift      # Prompt + parse for predictor model
│   │   └── ActionHistory.swift        # Rolling weighted history buffer
│   ├── Models/
│   │   ├── PredictedAction.swift      # Action type, coordinates, description
│   │   └── ActionHistoryEntry.swift   # History entry model
│   ├── UI/
│   │   ├── OverlayWindow.swift        # Transparent overlay for highlight
│   │   ├── PredictionLabel.swift      # Bottom-right ghost text label
│   │   └── MenuBarController.swift    # Menu bar icon + menu
│   └── Utilities/
│       ├── XMLActionParser.swift      # Parse vision model XML response
│       ├── CoordinateMapper.swift     # Screenshot ↔ screen coordinate mapping
│       └── PermissionsChecker.swift   # Screen Recording + Accessibility checks
```

---

## Data Flow Diagram

```
┌─────────────┐    1.5s idle    ┌──────────────┐
│ IdleDetector │───────────────→│ ScreenCapture │
│  (CGEvent)   │                │  (downscale)  │
└─────────────┘                └──────┬───────┘
       ↑                              │ base64 JPEG
       │ reset on                     ▼
       │ kb/click/scroll    ┌──────────────────┐
       │                    │  VisionAnalyzer   │
       │                    │  (Dedalus API)    │
       │                    │  → top 5-10 XML   │
       │                    └──────┬───────────┘
       │                           │
       │                           ▼
       │                    ┌──────────────────┐
       │                    │ ActionPredictor   │
       │                    │ (Gemini Flash)    │
       │                    │ + ActionHistory   │
       │                    │ → single action   │
       │                    └──────┬───────────┘
       │                           │
       │                           ▼
       │                    ┌──────────────────┐
       │                    │   Overlay UI      │
       │                    │ ghost text +      │
       │                    │ target highlight  │
       │                    └──────┬───────────┘
       │                           │
       │                     Tab pressed?
       │                    ┌──────┴──────┐
       │                    │ Yes         │ No (any other input)
       │                    ▼             ▼
       │             ┌────────────┐  ┌──────────┐
       └─────────────│  Execute   │  │ Dismiss  │
         (log action)│  Action    │  │ Overlay  │
                     └────────────┘  └──────────┘
```

---

## Configuration Summary

| Setting | Value | Configurable? |
|---------|-------|---------------|
| Idle timeout | 1.5 seconds | No (hardcoded v1) |
| Screenshot resolution | ~1920x1080 | No |
| Max candidate actions | 5-10 | No |
| History buffer size | 20 actions | No |
| Accept hotkey | Tab (when overlay visible) | No |
| Dismiss trigger | Any keystroke or click | No |
| Overlay position | Bottom-right | No |
| Overlay auto-dismiss | None (persists until activity) | No |
| API key | `DEDALUS_API_KEY` env var | N/A |

---

## Out of Scope (v1)

- Typing/text prediction
- Scroll prediction
- Drag-and-drop actions
- Keyboard shortcut prediction
- Multi-step action chaining
- Pre-analysis / speculative pipeline
- Usage analytics or tracking
- Automatic sensitive content detection
- Multi-display analysis
- Action confidence thresholds
- Persistent action history (across restarts)
- Settings UI / preferences window
- Automatic update mechanism
