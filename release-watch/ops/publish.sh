#!/usr/bin/env bash
set +x
set -eu
artifact=build/dist/release-watch.zip
git rev-parse HEAD > build/revision
url="${NEXUS_RAW_URL%/}/release-watch/$(cat build/revision).zip"
curl --proto '=https' --fail --silent --show-error --netrc-file "$AUTH_FILE" --upload-file "$artifact" "$url"
curl --proto '=https' --fail --silent --show-error --netrc-file "$AUTH_FILE" "$url" -o build/received.zip
cmp "$artifact" build/received.zip
