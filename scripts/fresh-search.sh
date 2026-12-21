#!/usr/bin/env bash
# Used by the Saturday 10:30 CV routine. Makes sure the job search has run today (UK date).
# If data/run.json on main is not dated today, it pushes a new time into data/search-request.txt, which
# starts the "Weekly search" workflow, then waits. Prints one last line:
#   FRESH    data/ in this checkout is today's search
#   WAITING  not finished yet: run this script once more
# WAIT_SECONDS (default 540) keeps one call under the 10 minute limit of the routine's shell.
set -u
cd "$(dirname "$0")/.." || exit 1
wait_s="${WAIT_SECONDS:-540}"
today=$(TZ=Europe/London date +%F)

sync_main() { git fetch -q origin main && git checkout -q -B main origin/main; }
is_fresh() { grep -q "^ *\"today\": \"$today\"" data/run.json; }

if [ -n "$(git status --porcelain)" ]; then echo "ERROR: checkout has unsaved changes"; exit 1; fi
sync_main || { echo "ERROR: could not read main"; exit 1; }
if is_fresh; then echo FRESH; exit 0; fi

# One request per 25 minutes, so a second call only waits.
last=$(date -d "$(cat data/search-request.txt 2>/dev/null)" +%s 2>/dev/null || echo 0)
if [ $(( $(date +%s) - last )) -gt 1500 ]; then
  for try in 1 2 3; do
    date -u +%FT%TZ > data/search-request.txt
    git add data/search-request.txt
    git -c user.name="next-step-bot" -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
      commit -q -m "Ask for today's search $today"
    if git push -q origin HEAD:main; then echo "Search asked for"; break; fi
    sync_main
    if [ "$try" = 3 ]; then echo "ERROR: could not ask for the search"; exit 1; fi
    sleep 5
  done
fi

end=$(( $(date +%s) + wait_s ))
while [ "$(date +%s)" -lt "$end" ]; do
  sleep 20
  sync_main
  if is_fresh; then echo FRESH; exit 0; fi
done
echo WAITING
