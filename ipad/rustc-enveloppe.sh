#!/bin/bash
# Comme la distribution officielle : bitcode embarqué (LTO de Firefox), et panic_abort compilé avec panic=abort
case " $* " in
  *" --crate-name panic_abort "*) exec "$@" -C embed-bitcode=yes -C panic=abort;;
  *" --crate-name "*) exec "$@" -C embed-bitcode=yes;;
esac
exec "$@"
