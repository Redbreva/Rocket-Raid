#!/bin/sh
# Runs the Swift tests, building outside iCloud Drive in ~/Developer/Builds/Rocket-Raid/.build.
cd "$(dirname "$0")" || exit 1
exec swift test --scratch-path "${ROCKET_RAID_BUILD_DIR:-$HOME/Developer/Builds/Rocket-Raid}/.build" "$@"
