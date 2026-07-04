# My Video Player

A cross-platform Flutter media player focused on local playback, network streams, desktop workflows, and media-library features.

## Project Quality Review

### Overall Assessment

This project is a full-featured multimedia player platform built with Flutter, not a starter-level sample app. It combines playback engine integration, media-library workflows, subtitle tooling, stream ingestion, desktop/mobile behavior, and advanced user controls in a single product surface.

The summary above was intentionally compressed. The implemented feature set is broader and more specific: it can open local media files, network streams, HLS and IPTV-style playlists, and multi-channel M3U/M3U8/PLS sources; it can search and download subtitles through OpenSubtitles; it can style subtitles; and it can apply multiple video filter presets such as Cinematic, Vivid, Bright & Clear, Night Mode, Vintage, Noir, and others.

The main quality gap is not functionality. It is maturity. The code is feature-rich, but automated tests are effectively absent, the player state layer is very large, and the documentation still does not explain the project well enough for new contributors.

### Feature Highlights

- Local playback for video and audio files.
- Network playback for direct URLs and streams.
- Live and IPTV-style source handling, including HLS (.m3u8), IPTV (.m3u), and DASH (.mpd) entry points.
- Multi-channel playlist detection and parsing for M3U/M3U8/PLS sources.
- OpenSubtitles integration for subtitle search and download with API-key support.
- Subtitle appearance controls such as size, color, outline, background opacity, position, bold, italic, and alignment.
- Video filter controls for brightness, contrast, saturation, hue, and gamma.
- Built-in video presets such as Default, Vivid, Natural Warm, Natural Cool, Cinematic, Cinematic Warm, Cinematic Teal & Orange, Noir, Warm Sunset, Cool Blue, Dreamy, Moody, Vintage, Retro 70s, Sepia, Faded Film, High Contrast, Bright & Clear, and Night Mode.
- Custom preset saving and restoration.
- Playback utilities such as screenshots, frame stepping, A-B looping, speed control, and chapter support.
- Library-oriented features such as playlists, bookmarks, watch history, stream history, and repeat/shuffle behavior.
- Device and platform features such as casting, PiP, desktop drag-and-drop, keyboard hotkeys, fullscreen handling, wake lock, and custom theming.

### Feature Matrix (Capability -> Implementation)

| Capability | What It Does | Primary Files |
|---|---|---|
| Core playback | Opens files/URLs, play/pause/seek, speed, volume, fullscreen, stream retry logic | `lib/providers/player_provider.dart`, `lib/widgets/video_player_widget.dart`, `lib/screens/main_screen.dart` |
| Live streams and IPTV playlists | Handles stream URLs, detects playlist URLs, parses multi-entry channel lists, opens first channel and loads full list | `lib/widgets/enhanced_network_stream_dialog.dart`, `lib/services/playlist_service.dart`, `lib/providers/playlist_provider.dart` |
| Playlist import/export | Imports M3U/M3U8/PLS and exports M3U; includes metadata fields like group and logo | `lib/services/playlist_service.dart`, `lib/providers/playlist_provider.dart` |
| Subtitle search/download | Integrates OpenSubtitles API, searches by query/language, downloads subtitle files to local cache | `lib/services/subtitle_download_service.dart`, `lib/widgets/subtitle_download_dialog.dart`, `lib/providers/settings_provider.dart` |
| Subtitle styling | Applies runtime subtitle style controls (size/color/bold/italic/outline/background/position/alignment) | `lib/providers/settings_provider.dart`, `lib/providers/player_provider.dart`, `lib/widgets/subtitle_style_dialog.dart` |
| Video filters and presets | Manual filter sliders and rich built-in/custom presets; LUT support | `lib/widgets/video_filter_dialog.dart`, `lib/models/video_preset.dart`, `lib/providers/player_provider.dart`, `lib/services/lut_service.dart` |
| Audio equalizer | 10-band EQ, built-in and custom presets, persisted settings | `lib/providers/equalizer_provider.dart`, `lib/widgets/equalizer_dialog.dart`, `lib/widgets/video_player_widget.dart` |
| Bookmarking and continue flows | Per-media bookmarks, continue-watching dialog, watch progress persistence | `lib/providers/bookmark_provider.dart`, `lib/widgets/bookmarks_dialog.dart`, `lib/providers/history_provider.dart`, `lib/widgets/continue_watching_dialog.dart` |
| Casting | Device discovery and cast state handling (DLNA path implemented, Chromecast/AirPlay types modeled) | `lib/providers/cast_provider.dart`, `lib/widgets/cast_dialog.dart`, `lib/services/android_cast_service.dart` |
| Picture-in-picture | Desktop mini-player mode and Android PiP integration path | `lib/providers/pip_provider.dart`, `lib/services/android_pip_service.dart`, `lib/widgets/pip_controls.dart` |
| Screenshots and clips | Single/burst screenshots and FFmpeg-based clip export workflow | `lib/providers/player_provider.dart`, `lib/widgets/burst_screenshot_dialog.dart`, `lib/services/video_clip_service.dart`, `lib/widgets/video_clip_dialog.dart` |
| Desktop UX and hotkeys | Drag-drop files, custom hotkeys, title bar actions, advanced context menus | `lib/screens/main_screen.dart`, `lib/providers/hotkey_provider.dart`, `lib/widgets/common/custom_title_bar.dart`, `lib/widgets/video_player_widget.dart` |

### Analysis Method Used

- Read application bootstrap and provider wiring to understand architecture boundaries.
- Inspected core providers and services for implemented behavior, not just declared dependencies.
- Mapped UI dialogs/context-menu actions to provider/service methods to verify feature reachability.
- Verified stream, subtitle, filter, playlist, cast, PiP, and history/bookmark paths in code.
- Checked analyzer state and test footprint to evaluate quality maturity separately from feature breadth.

### What The Project Does Well

- Clear folder separation across `providers`, `services`, `screens`, `widgets`, `models`, and `theme`.
- Strong media-player scope with real user-facing features rather than demo-only UI.
- Good cross-platform intent, especially for desktop behavior, keyboard shortcuts, drag-and-drop, fullscreen handling, and mobile orientation control.
- Deliberate theming and a custom visual style instead of default Flutter styling.
- Persistent settings and media workflows for playlists, history, bookmarks, hotkeys, subtitles, and stream history.
- Practical handling for live media sources, IPTV-style playlists, and remote network streams.
- A real subtitle workflow, not just subtitle rendering: search, download, cache, and style controls are all present.
- Rich visual tuning with named presets and fine-grained filter sliders.

### Main Quality Risks

- `PlayerProvider` is too large and mixes many responsibilities: playback, subtitles, filters, codec fallback, track management, retry logic, screenshots, and more.
- Error handling is mostly log-based, with limited recovery UX and little structured reporting.
- The app currently has only the default Flutter widget test, so real behavior is not covered.
- SharedPreferences-based persistence has no visible schema migration strategy.
- Platform-specific logic is spread across multiple layers, which makes future changes harder to reason about.

### Subsystem Review

#### Architecture

The architecture is generally sound. The app is organized around providers and services instead of a single monolithic UI layer. That gives it a good base for long-term maintenance.

The downside is that some boundaries have become blurred over time. The central player state class is doing much more than state management, which increases the cost of change.

#### Playback

Playback is the strongest part of the project. The app integrates a real media engine, supports local files and streams, handles codec and platform fallback cases, and exposes a broad set of controls.

The tradeoff is complexity. The fallback logic is practical, but it is deeply embedded in the player state and would be difficult to test or modify in isolation.

#### Playlist, History, and Bookmarks

These features are useful and product-oriented. The code supports playlist persistence, smart filtering, play counts, watch history, and bookmarks in a way that makes the app feel like a full media tool.

The main concern is future data compatibility. The persistence approach is simple and effective today, but it will need versioning or migration support if stored formats change.

#### UI and Interaction

The UI is clearly designed for practical use. Desktop drag-and-drop, hotkeys, fullscreen behavior, splash handling, and mobile-safe layout handling all show attention to real workflows.

The main screen is also carrying a lot of orchestration responsibility, so it is likely to become harder to maintain unless more logic is moved into dedicated components.

#### Services and Platform Support

The service layer is a good sign. Thumbnail generation, subtitle downloading, gesture logic, casting, PiP, and notifications are separated out instead of being mixed into the UI.

That said, the app is not web-ready in practice because it relies heavily on `dart:io` and `Platform` checks.

#### Theming

The theme system is better than average for a project of this size. It uses custom colors, Material 3, and both dark and light themes. The app does not look like a template.

#### Testing and Documentation

This is the weakest area. The repository still contains the default smoke test, which does not validate the app’s actual behavior. The README now reflects the project better, but the repo still needs proper setup, feature, and workflow documentation.

### File-by-File Analysis (Most Important Areas)

- `lib/main.dart`
	- Responsibility: app bootstrap, platform initialization, provider composition, theme wiring.
	- Quality note: strong startup pragmatism (window manager setup, filesystem preparation, deferred heavy services on mobile).
	- Risk note: startup flow is increasingly complex and should eventually be split into bootstrapping helpers.

- `lib/providers/player_provider.dart`
	- Responsibility: playback state, stream handling, codec fallback, tracks, subtitles, filters, presets, screenshots, chapters, and window integrations.
	- Quality note: feature-dense and practical for real-world media scenarios.
	- Risk note: too many concerns in one class; hardest file to maintain and test safely.

- `lib/widgets/video_player_widget.dart`
	- Responsibility: main playback surface, context menu actions, dialogs, gesture overlays, control integrations.
	- Quality note: very strong interaction coverage for desktop and mobile usage.
	- Risk note: large orchestration surface; likely hotspot for UI regressions when adding features.

- `lib/services/playlist_service.dart`
	- Responsibility: M3U/M3U8/PLS import/export, remote playlist fetch, multi-entry detection, isolate-based parsing.
	- Quality note: good performance-aware design using isolate parsing for heavy playlist work.
	- Risk note: parser complexity and format edge cases should be protected by dedicated tests.

- `lib/widgets/enhanced_network_stream_dialog.dart`
	- Responsibility: stream URL UX, recent streams, playlist URL handling, channel list ingestion.
	- Quality note: translates technical stream behavior into user-friendly workflow.
	- Risk note: mixed UI and orchestration logic could be split for cleaner testability.

- `lib/services/subtitle_download_service.dart`
	- Responsibility: OpenSubtitles search/download API integration and subtitle cache management.
	- Quality note: concrete end-to-end subtitle workflow, not just local subtitle loading.
	- Risk note: contains a hardcoded default API key and network error handling that should be hardened for production.

- `lib/providers/settings_provider.dart`
	- Responsibility: general settings and subtitle style persistence plus OpenSubtitles API key storage.
	- Quality note: practical subtitle customization surface with persistent user preferences.
	- Risk note: grows quickly as a catch-all settings store; consider domain splits over time.

- `lib/models/video_preset.dart` and `lib/widgets/video_filter_dialog.dart`
	- Responsibility: built-in visual presets, custom preset workflow, and filter controls.
	- Quality note: unusually rich visual tuning for a Flutter player app.
	- Risk note: behavior should be covered with snapshot or integration-like validation to avoid drift.

- `lib/providers/equalizer_provider.dart`
	- Responsibility: 10-band EQ state, built-in/custom presets, persistence, filter callback output.
	- Quality note: solid audio-feature depth with practical presets.
	- Risk note: callback-based coupling to playback should be tested for failure and reset scenarios.

- `lib/providers/cast_provider.dart`
	- Responsibility: cast device discovery, connection state, media cast controls.
	- Quality note: good foundation for casting with DLNA path active.
	- Risk note: multi-protocol support is modeled but partial; behavior should be clearly documented as implemented vs planned.

### Priority Ranking

#### Highest-Impact Strengths

1. Feature depth is strong and clearly focused on real media-player use cases.
2. The codebase has a meaningful modular shape.
3. Desktop and mobile platform handling is practical and thoughtful.
4. Theming and UI polish are above baseline.
5. Persistent user workflows make the app feel complete.

#### Highest-Impact Weaknesses

1. Automated test coverage is effectively missing.
2. `PlayerProvider` is too large and too central.
3. Platform-specific and fallback logic is complex and scattered.
4. Persistence lacks migration/versioning strategy.
5. Documentation is still thin for a project of this scope.

### Quality Rating

- Architecture: 7/10
- Feature depth: 9/10
- Maintainability: 5.5/10
- Test maturity: 1.5/10
- Documentation: 1/10
- Overall project quality: 6/10

### Recommended Next Steps

1. Add real tests for playback, playlist persistence, bookmarks, and settings.
2. Split `PlayerProvider` into smaller focused providers or services.
3. Add README sections for setup, architecture, and feature overview.
4. Introduce persistence versioning or migration helpers.
5. Centralize platform fallback and recovery logic so it is easier to debug.
