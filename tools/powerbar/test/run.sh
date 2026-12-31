#!/bin/bash
# The refresh-rate logic on its own, on any Mac: no driver, no display.
set -e; cd "$(dirname "$0")"; O=$(mktemp -d)
{ echo 'import Foundation'; sed -n '/^\/\/ begin PanelRate/,/^\/\/ end PanelRate/p' ../powerbar.swift; } > "$O/logic.swift"; cp rate.swift "$O/main.swift"
swiftc "$O/logic.swift" "$O/main.swift" -o "$O/t" && "$O/t"
