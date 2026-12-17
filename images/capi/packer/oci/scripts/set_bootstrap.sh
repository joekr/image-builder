#!/usr/bin/env bash
# Copyright 2021 The Kubernetes Authors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -o errexit
set -o nounset
set -o pipefail

umask 077
output=${1:-packer/oci/scripts/winrm_bootstrap.txt}

# Keep the password out of process arguments and PowerShell syntax.
password=$(printf '%s' "${OPC_USER_PASSWORD:?Set OPC_USER_PASSWORD}" | base64 | tr -d '\r\n')
template=$(<packer/oci/scripts/winrm_bootstrap_template.txt)
[[ "$template" == *'__OPC_PASSWORD_BASE64__'* ]]
printf '%s\n' "${template/__OPC_PASSWORD_BASE64__/$password}" > "$output"
