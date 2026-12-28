#!/bin/bash
set -eu
cd "$(dirname "$0")"
exec bash tests/observe-phone.sh
