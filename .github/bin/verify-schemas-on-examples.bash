#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
#
# Hook: hook-post-docker-tests
#
# Checks the two schemas against the examples. Every file in src/examples must
# pass the schema it is named for (index*.yaml, part*.yaml), and every file in
# src/examples/invalid must be refused by it.
#
# A schema that accepts anything passes the first half. The second half is
# what shows the rules are really in it: each invalid example breaks one rule.
#
# Runs after token substitution, so the schemas have their version. The
# examples carry the same ${Version} token in their apiVersion and get it
# filled in here, since a schema accepts its own version only.
#
# Inputs (provided by the build):
#   OUTPUT_SUB_PATH            - Build output directory
#   VERSION                    - The version being built
#   DOCKER_PLATFORM            - To find the substituted schemas
#   SCHEMA_VALIDATION_COMMAND  - Schema validator: <schema-file> <target-file>

set -euo pipefail

SCHEMA_VALIDATION_COMMAND="${SCHEMA_VALIDATION_COMMAND:?SCHEMA_VALIDATION_COMMAND is required - provided by the build}"
OUTPUT_SUB_PATH="${OUTPUT_SUB_PATH:?OUTPUT_SUB_PATH is required}"
VERSION="${VERSION:?VERSION is required}"
DOCKER_PLATFORM="${DOCKER_PLATFORM:-linux/amd64}"

# Multi-platform builds have a dir per platform with the same content: use the first
if [[ "${DOCKER_PLATFORM}" == *,* ]]; then
  first_platform="${DOCKER_PLATFORM%%,*}"
  yaml_dir="${OUTPUT_SUB_PATH}/docker-${first_platform//\//-}/substituted/yaml"
else
  yaml_dir="${OUTPUT_SUB_PATH}/docker/substituted/yaml"
fi

# Usage: schema_for <index|part> - prints the versioned schema file
schema_for() {
  local schema_file="${yaml_dir}/spec-environment-content-data-schema-${1}-${VERSION}.yaml"
  if [[ ! -f "${schema_file}" ]]; then
    echo "ERROR: No ${1} schema at ${schema_file}" >&2
    exit 1
  fi
  echo "${schema_file}"
}

index_schema=$(schema_for index)
part_schema=$(schema_for part)
echo "Index schema: ${index_schema}"
echo "Part schema:  ${part_schema}"

examples_dir="${OUTPUT_SUB_PATH}/examples-substituted"
rm -rf "${examples_dir}"
mkdir -p "${examples_dir}/invalid"

failed=0
checked=0

# Usage: check_example <source-file> <valid|invalid>
check_example() {
  local source_file="${1}" expected="${2}"
  local name="${source_file#src/examples/}"
  local substituted="${examples_dir}/${name}"
  local schema_file result_file="${examples_dir}/${name}.result"

  case "${name##*/}" in
    index*) schema_file="${index_schema}" ;;
    part*) schema_file="${part_schema}" ;;
    *)
      echo "ERROR: ${source_file} is named for neither schema (index*.yaml or part*.yaml)"
      failed=$((failed + 1))
      return 0
      ;;
  esac

  sed "s/\${Version}/${VERSION}/g" "${source_file}" > "${substituted}"
  checked=$((checked + 1))

  if "${SCHEMA_VALIDATION_COMMAND}" "${schema_file}" "${substituted}" > "${result_file}" 2>&1; then
    if [[ "${expected}" == "valid" ]]; then
      echo "  ${name}: accepted, as it should be"
    else
      echo "ERROR: ${name} was accepted and must be refused"
      failed=$((failed + 1))
    fi
  else
    if [[ "${expected}" == "invalid" ]]; then
      echo "  ${name}: refused, as it should be"
    else
      echo "ERROR: ${name} was refused and must be accepted:"
      cat "${result_file}"
      failed=$((failed + 1))
    fi
  fi
}

echo ""
echo "Examples that must be accepted..."
for example in src/examples/*.yaml; do
  [[ -f "${example}" ]] || continue
  check_example "${example}" valid
done

echo ""
echo "Examples that must be refused..."
for example in src/examples/invalid/*.yaml; do
  [[ -f "${example}" ]] || continue
  check_example "${example}" invalid
done

echo ""
if [[ "${checked}" -eq 0 ]]; then
  echo "ERROR: no examples were found under src/examples"
  exit 1
fi
if [[ "${failed}" -ne 0 ]]; then
  echo "ERROR: ${failed} of ${checked} example(s) did not go as they must"
  exit 1
fi
echo "All ${checked} example(s) went as they must"
