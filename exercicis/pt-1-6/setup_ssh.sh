#!/usr/bin/env bash
# =============================================================================
# setup_ssh.sh - Configuració SSH local per a la pràctica pt-1-6
# =============================================================================
# Aquest script:
#   1. Mou les claus .pem generades per Terraform (bastion.pem i private-N.pem)
#      al directori ~/.ssh/.
#   2. Aplica permisos 400 a les claus privades.
#   3. Afegeix el contingut de ssh_config_per_connectar.txt a ~/.ssh/config
#      dins d'un bloc amb marcadors, sense duplicar-lo si ja existeix.
#
# És idempotent: es pot executar tantes vegades com calgui.
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SSH_DIR="${HOME}/.ssh"
CONFIG_FILE="${SSH_DIR}/config"
SOURCE_CONFIG="${SCRIPT_DIR}/ssh_config_per_connectar.txt"

MARKER_BEGIN="# >>> pt-1-6 ProxyJump config >>>"
MARKER_END="# <<< pt-1-6 ProxyJump config <<<"

# Colors només si la sortida és un terminal.
if [ -t 1 ]; then
  GREEN="\033[0;32m"; YELLOW="\033[0;33m"; RED="\033[0;31m"; NC="\033[0m"
else
  GREEN=""; YELLOW=""; RED=""; NC=""
fi

info()  { echo -e "${GREEN}[OK]${NC} $*"; }
warn()  { echo -e "${YELLOW}[AVÍS]${NC} $*"; }
error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# -----------------------------------------------------------------------------
# 1. Preparar ~/.ssh
# -----------------------------------------------------------------------------
mkdir -p "${SSH_DIR}"
chmod 700 "${SSH_DIR}"

# -----------------------------------------------------------------------------
# 2. Moure les claus .pem i aplicar permisos 400
# -----------------------------------------------------------------------------
shopt -s nullglob
PEM_FILES=("${SCRIPT_DIR}/bastion.pem" "${SCRIPT_DIR}"/private-*.pem)

if [ "${#PEM_FILES[@]}" -eq 0 ]; then
  warn "No s'han trobat fitxers .pem a ${SCRIPT_DIR}."
  warn "Executa primer 'terraform apply' o comprova que les claus hi siguin."
else
  for pem in "${PEM_FILES[@]}"; do
    # Només movem fitxers regulars (no enllaços simbòlics ja creats).
    if [ -f "${pem}" ] && [ ! -L "${pem}" ]; then
      name="$(basename "${pem}")"
      mv -f "${pem}" "${SSH_DIR}/"
      chmod 400 "${SSH_DIR}/${name}"
      # Enllaç simbòlic al directori de treball perquè Terraform no detecti
      # que la clau ha desaparegut (el contingut real només és a ~/.ssh).
      ln -sf "${SSH_DIR}/${name}" "${pem}"
      info "Clau moguda a ~/.ssh/${name} (permisos 400)."
    fi
  done
fi

# Si ja hi havia claus a ~/.ssh, assegurem igualment els permisos.
for pem in "${SSH_DIR}/bastion.pem" "${SSH_DIR}"/private-*.pem; do
  [ -f "${pem}" ] && chmod 400 "${pem}" || true
done

# -----------------------------------------------------------------------------
# 3. Actualitzar ~/.ssh/config de forma idempotent
# -----------------------------------------------------------------------------
if [ ! -f "${SOURCE_CONFIG}" ]; then
  error "No existeix ${SOURCE_CONFIG}."
  error "Executa 'terraform apply' per generar-lo."
  exit 1
fi

touch "${CONFIG_FILE}"
chmod 600 "${CONFIG_FILE}"

TMP_CONFIG="$(mktemp)"
trap 'rm -f "${TMP_CONFIG}"' EXIT

# Elimina un bloc previ (si existeix) per tornar-lo a afegir actualitzat.
awk -v begin="${MARKER_BEGIN}" -v end="${MARKER_END}" '
  $0 == begin { skip = 1; next }
  $0 == end   { skip = 0; next }
  !skip       { print }
' "${CONFIG_FILE}" > "${TMP_CONFIG}"

# Afegeix el bloc nou amb el contingut generat per Terraform.
{
  echo ""
  echo "${MARKER_BEGIN}"
  echo "# Generat automàticament per terraform apply (pt-1-6). No editar a mà."
  cat "${SOURCE_CONFIG}"
  echo "${MARKER_END}"
} >> "${TMP_CONFIG}"

mv "${TMP_CONFIG}" "${CONFIG_FILE}"
chmod 600 "${CONFIG_FILE}"
trap - EXIT

info "Configuració ProxyJump afegida/actualitzada a ~/.ssh/config."

# -----------------------------------------------------------------------------
# 4. Resum
# -----------------------------------------------------------------------------
echo ""
echo "Claus disponibles a ${SSH_DIR}:"
for pem in "${SSH_DIR}/bastion.pem" "${SSH_DIR}"/private-*.pem; do
  [ -f "${pem}" ] && echo "  - $(basename "${pem}")" || true
done

echo ""
echo "Ja pots connectar-te:"
echo "  ssh bastion"
for pem in "${SSH_DIR}"/private-*.pem; do
  [ -f "${pem}" ] || continue
  name="$(basename "${pem}" .pem)"
  echo "  ssh ${name}"
done
