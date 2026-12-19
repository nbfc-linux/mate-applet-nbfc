#!/bin/sh

# Vendor the nbfc client library (nbfc.h/c, nxjson.c/h) from
# https://github.com/nbfc-linux/nbfc-lib into src/. The checkout lives in
# nbfc-lib/ and is gitignored; src/ carries the vendored copies.

set -e

cd "$(dirname "$0")"

if [ -d nbfc-lib/.git ]; then
  git -C nbfc-lib pull --ff-only
else
  git clone --depth 1 https://github.com/nbfc-linux/nbfc-lib nbfc-lib
fi

cp nbfc-lib/nbfc.h nbfc-lib/nbfc.c nbfc-lib/nxjson.c nbfc-lib/nxjson.h src/