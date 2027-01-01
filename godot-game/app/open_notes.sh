#!/bin/bash
# open_notes.sh RUN_ID DIR: the notes that the "App notes" run fetched, opened into DIR (keep DIR out of the repository).
# To fetch: change the last line of app/notes.txt and push; the run takes about a minute.
set -eo pipefail
r=repos/grigorreverie/human-citizen; k=${NOTES_KEY:-/mnt/project-files/human-citizen/iphone-app/notes-private.pem}
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
id=$(gh api "$r/actions/runs/$1/artifacts" --jq '.artifacts[]|select(.name=="notes")|.id')
gh api "$r/actions/artifacts/$id/zip" > "$t/n.zip"
python3 -I -m zipfile -e "$t/n.zip" "$t"
mkdir -p "$2"
openssl smime -decrypt -binary -inform DER -in "$t/notes.locked" -inkey "$k" | tar -xz --no-same-owner -C "$2"
ls -la "$2"
