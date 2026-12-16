#!/bin/zsh
set -eu
cd "${0:A:h}/../.."
resources=/Applications/ChatGPT.app/Contents/Resources
export PATH="$resources:$resources/codex-cli/CodexCLI.app/Contents/MacOS:$PATH"
exec node Tools/idea_book.js
