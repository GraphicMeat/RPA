After the feature is done and its tests pass, record a short screen video (under 60 seconds) of the real app using it.
- Drive the real flow with the project's own UI automation: Playwright recordVideo for web or Electron, `xcrun simctl io booted recordVideo` for the iOS simulator, `screencapture -v` or the app's test rig on macOS.
- Focus on the clicks: show the pointer, highlight each click, pause about a second after each so the result is visible, and crop or zoom to the area in use, not the whole desktop.
- Use mock or demo data, never real personal data.
Save it as MP4 to ~/.harness/media/<project>/<yyyy-mm-dd>-<short-slug>/ (outside the repo; never commit media) and report the path.
