#!/usr/bin/env bash
# Only time out the command this script starts; never stop a shared service.
set -euo pipefail
if (( $# < 2 )) || ! [[ "$1" =~ ^[1-9][0-9]{0,2}$ ]]; then
    echo 'Usage: run-with-deadline.sh SECONDS COMMAND [ARGS...]' >&2
    exit 2
fi
exec /usr/bin/perl -e 'my $seconds = shift; alarm $seconds; exec @ARGV or die "Cannot run command: $!";' "$@"
