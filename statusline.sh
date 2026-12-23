#!/bin/sh
# Status line of Claude Code: stores the plan limits for Claude Usage Bar and shows them.
# shortcut: the last session to report wins, compare the values if several sessions disagree.
folder="$HOME/Library/Application Support/ClaudeUsageBar"
input=$(cat)
limits=$(printf '%s' "$input" | /usr/bin/jq -c 'objects | .rate_limits | objects | . + {updated_at: now}')
if [ -n "$limits" ]; then
  mkdir -p "$folder"
  printf '%s\n' "$limits" > "$folder/limits.json.$$" && mv "$folder/limits.json.$$" "$folder/limits.json"
fi
# Control characters could change the terminal, so they are removed.
printf '%s' "$input" | /usr/bin/jq -r 'objects | [(.model.display_name? | strings),
  (.rate_limits.five_hour.used_percentage? | numbers | "5 Std. \(round) %"),
  (.rate_limits.seven_day.used_percentage? | numbers | "7 Tage \(round) %")] | join(" · ") | gsub("[[:cntrl:]]"; "")'
