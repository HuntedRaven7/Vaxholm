#!/bin/bash
set -euo pipefail

output=${1:-mkosi.output}
syft scan "dir:$output" -o spdx-json=sbom.spdx.json
trivy sbom sbom.spdx.json --exit-code 1 --severity CRITICAL,HIGH --no-progress
