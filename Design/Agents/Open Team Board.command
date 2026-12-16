#!/bin/zsh
set -eu
cd "${0:A:h}/../.."
page=$(/usr/bin/ruby Tools/team.rb refresh)
/usr/bin/open "$page"
echo "Aquarium team board is live. Press Control-C to stop refreshing Git status."
while sleep 10; do
  /usr/bin/ruby Tools/team.rb refresh >/dev/null
done
