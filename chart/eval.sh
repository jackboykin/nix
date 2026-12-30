#!/bin/sh
cd "$(dirname "$0")/.." || exit
nix eval --impure --raw --show-trace --expr "(import ./.).${2:-orion}.config.system.build.toplevel.drvPath" 2>/tmp/ev.err && echo || grep -v '^ *|' /tmp/ev.err | tail -${1:-9}
