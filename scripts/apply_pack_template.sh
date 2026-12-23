#!/usr/bin/env bash
# Write the Yes Human pack workspace files into a pack checkout (overwrites them).
# Usage: scripts/apply_pack_template.sh <pack_dir>
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
TPL="${HERE}/templates/pack"
PACK="${1:?Usage: apply_pack_template.sh <pack_dir>}"
YAML="${PACK}/yeshuman.yaml"

[[ -f "${YAML}" ]] || { echo "No yeshuman.yaml in ${PACK}" >&2; exit 1; }
field() { sed -n "s/^$1:[[:space:]]*//p" "${YAML}" | head -1 | tr -d "\"' "; }
HANDLE="$(field handle)"; API_PORT="$(field api_port)"; UI_PORT="$(field ui_port)"
# labs_port is the pre-rename key; the platform still accepts it.
[[ -n "${UI_PORT}" ]] || UI_PORT="$(field labs_port)"
[[ -n "${HANDLE}" && -n "${API_PORT}" && -n "${UI_PORT}" ]] || { echo "yeshuman.yaml needs handle, api_port, ui_port" >&2; exit 1; }
ORIGIN_URL="$(field origin_url)"
ORIGIN_WORKFLOW=""
if [[ -n "${ORIGIN_URL}" ]]; then
  [[ "${ORIGIN_URL}" =~ ^https://[A-Za-z0-9._/-]+$ ]] || { echo "yeshuman.yaml origin_url must be a plain https:// URL" >&2; exit 1; }
  ORIGIN_WORKFLOW=" Use the Origin workflow for this repo: open and review pull requests on Origin at ${ORIGIN_URL}."
fi

mkdir -p "${PACK}/.cursor"
sed -e "s|__ORIGIN_WORKFLOW__|${ORIGIN_WORKFLOW}|" "${TPL}/AGENTS.md" > "${PACK}/AGENTS.md"
cp "${TPL}/.cursor/install.sh" "${TPL}/.cursor/Dockerfile" "${PACK}/.cursor/"
chmod +x "${PACK}/.cursor/install.sh"
# Interim until team marketplace Cloud attach works: Cloud Agents load
# project skills/rules from the pack clone (.cursor/skills, .cursor/rules).
# Do not clone the plugin in install.sh / Dockerfile / environment.json.
# Yes Human skills retired from the template: remove the pack's managed copy.
for retired in yeshuman-pack-tools yeshuman-linear-evidence; do
  rm -rf "${PACK}/.cursor/skills/${retired}"
done
if [[ -d "${TPL}/.cursor/skills" ]]; then
  mkdir -p "${PACK}/.cursor/skills"
  cp -R "${TPL}/.cursor/skills/." "${PACK}/.cursor/skills/"
fi
if [[ -d "${TPL}/.cursor/rules" ]]; then
  mkdir -p "${PACK}/.cursor/rules"
  cp -R "${TPL}/.cursor/rules/." "${PACK}/.cursor/rules/"
fi
cp "${TPL}/CLAUDE.md" "${PACK}/CLAUDE.md"
mkdir -p "${PACK}/.github/ISSUE_TEMPLATE"
cp "${TPL}/.github/ISSUE_TEMPLATE/"* "${PACK}/.github/ISSUE_TEMPLATE/"
cp "${TPL}/.github/pull_request_template.md" "${PACK}/.github/pull_request_template.md"
mkdir -p "${PACK}/.github/workflows"
cp "${TPL}/.github/workflows/ci.yml" "${PACK}/.github/workflows/ci.yml"
mkdir -p "${PACK}/deploy"
find "${TPL}/deploy" -maxdepth 1 -type f -exec cp {} "${PACK}/deploy/" \;
# Railway stopped using config files (deprecated; ignored from 2027-01-01). Build and deploy settings
# live on each service (yeshuman-ops scripts/railway_settings.py). Remove the pack's old copies.
rm -f "${PACK}/deploy/api.railway.toml" "${PACK}/deploy/ui.railway.toml"
# The production platform pin is the pack's own (moved by yeshuman-ops scripts/pin_platform.py): create it, never overwrite it.
if [ ! -f "${PACK}/deploy/platform-ref" ]; then
  printf '%s\n' "# Platform ref production builds clone: a prod/<UTC> tag from yeshuman-ops scripts/promote.py." \
    "# Staging ignores it (YESHUMAN_PLATFORM_REF=staging). Change it only in a platform pin PR, not in a feature PR." \
    "master" > "${PACK}/deploy/platform-ref"
fi
HANDLE_ENV="$(printf '%s' "${HANDLE}" | tr '[:lower:]-' '[:upper:]_')"
# perl -pi behaves the same on GNU and BSD (macOS); sed -i does not.
perl -pi -e "s/__HANDLE_ENV__/${HANDLE_ENV}/g" "${PACK}/deploy/ui.Dockerfile"
cp "${TPL}/.dockerignore" "${PACK}/.dockerignore"
sed -e "s/__HANDLE__/${HANDLE}/g" -e "s/__API_PORT__/${API_PORT}/g" -e "s/__UI_PORT__/${UI_PORT}/g" \
  "${TPL}/.cursor/environment.json.tmpl" > "${PACK}/.cursor/environment.json"
if [[ -d "${PACK}/jobs" ]]; then
  perl -pi -e "s/(\"API\", \"port\": ${API_PORT} \})/\$1,\n    { \"name\": \"Jobs\", \"port\": 3008 }/" "${PACK}/.cursor/environment.json"
fi
while IFS= read -r line; do
  grep -qxF "${line}" "${PACK}/.gitignore" 2>/dev/null || echo "${line}" >> "${PACK}/.gitignore"
done < "${TPL}/.gitignore"

echo "Applied pack template to ${PACK} (${HANDLE}: ui ${UI_PORT}, api ${API_PORT})"

REMOTE="$(git -C "${PACK}" remote get-url origin 2>/dev/null | sed -E 's#^(https://([^@]+@)?github\.com/|git@github\.com:)##; s#\.git/?$##; s#/$##')"
if [[ "${REMOTE}" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ ]]; then
  "${HERE}/scripts/ensure_pack_labels.sh" "${REMOTE}" || echo "Labels not created; run scripts/ensure_pack_labels.sh ${REMOTE} with an Issues: write token." >&2
fi
