#!/usr/bin/env bash
set -euo pipefail

root=${IFRL_CI_ROOT:-${IFRL_SRC:?run inside nix develop}}
exec bash "$root/ci/bazel-coverage.sh" \
  --lockfile_mode=error --override_module="ifrl=$root" \
  --instrumentation_filter='^//:' //:design_test
