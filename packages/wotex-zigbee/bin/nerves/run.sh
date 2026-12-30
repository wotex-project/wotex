#!/bin/sh
set -eu

# Reproduce the absolute compilation source root on a private tmpfs.
# The same archive helper then checks the exact paths for both consumers.
cd "$CONSUMER"
ln -s /bundle/test test
mkdir -p _build/test
ln -s /bundle/lib _build/test/lib

export ERL_ROOTDIR=/sysroot/usr/lib/erlang
export PATH="/tool/bin:$ERL_ROOTDIR/bin:$PATH"
export ERL_FLAGS="+S 2:2"

elixir -pa "$PWD/_build/test/lib/circuits_uart/ebin" \
  -pa "$PWD/_build/test/lib/wotex_zigbee/ebin" /bundle/suite.exs "$@"
cat suite.json
