# Changelog

This project follows [Semantic Versioning](https://semver.org/).

## 0.4.0

### Added

- Support chat: `FeaturamaSupportView` and a separate entry in `FeaturamaView` with a badge for unread replies. Needs a project with support chat turned on; the entry is hidden otherwise.
- Images in support messages and feature requests, with full-screen preview.
- `FeaturamaSdk.identify` to tell the project whether a user pays, their plan, customer ID, name, email and custom attributes.
- Push notifications: `FeaturamaAppDelegate`, `registerPushToken`, `handleNotificationTap`, `featuramaNotificationHandler()` and `FeaturamaNotification`. The SDK asks for the permission after the first message or request, only in apps that forward their device token. Opt out with `requestsPushPermission: false`.
- Translations for German, French, Spanish, Portuguese, Italian, Dutch, Polish, Japanese, Korean and Chinese with `FeaturamaStrings.localized(_:)`.
- Card that asks for an App Store review after a user's request ships. Needs an App Store link in the project settings.
- Editing your own requests and loading further pages in `FeaturamaView`.
- `FeaturamaView(requestId:)` opens a request directly.
- Dynamic Type and VoiceOver labels in all views.
- Privacy manifest.

### Changed

- The default API is `https://newapi.featurama.app`.
- Views use the device language if you do not pass `strings`. Use `strings: .localized(.english)` to keep English texts.
- Comments show the date and time in the language of the UI.
- Connection problems show a translated text instead of a technical one.
- API responses are no longer cached on disk.

### Fixed

- The package builds for watchOS again.

Older versions are listed in the [GitHub releases](https://github.com/vibelabsdotto/featurama-swift/releases).
