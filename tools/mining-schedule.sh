#!/bin/bash
# Runs tools/mine.sh on the first day of every month (launchd; a Mac that was asleep runs it on wake),
# so "run the analysis" starts from a file that is already there.
#   tools/mining-schedule.sh print       show the launchd agent
#   tools/mining-schedule.sh install     write it to ~/Library/LaunchAgents and load it
#   tools/mining-schedule.sh uninstall   unload and remove it
# RPA_MINE_PROJECTS (colon separated) set at install time is kept for the scheduled runs.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LABEL="com.graphicmeat.rpa-mining"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
plist() {
cat <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$ROOT/tools/mine.sh</string></array>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string>
    <key>RPA_MINE_PROJECTS</key><string>${RPA_MINE_PROJECTS:-}</string>
  </dict>
  <key>StartCalendarInterval</key>
  <dict><key>Day</key><integer>1</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>0</integer></dict>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/rpa-mining.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/rpa-mining.log</string>
</dict>
</plist>
EOF
}
case "${1:-print}" in
  print) plist ;;
  install)
    mkdir -p "$(dirname "$PLIST")"; plist > "$PLIST"
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
    launchctl bootstrap "gui/$(id -u)" "$PLIST" && echo "installed $PLIST (runs $ROOT/tools/mine.sh on day 1 of each month, 09:00)" ;;
  uninstall)
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null; rm -f "$PLIST"; echo "removed $PLIST" ;;
  *) echo "usage: mining-schedule.sh print|install|uninstall" >&2; exit 2 ;;
esac
