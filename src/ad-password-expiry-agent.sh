#!/usr/bin/env bash
set -euo pipefail

APP_NAME="ad-password-expiry-agent"
CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/${APP_NAME}/agent.conf"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/${APP_NAME}"
LOG_FILE="${STATE_DIR}/agent.log"
DEFAULT_NOTIFY_DAYS=14
DEFAULT_LANG="auto"

mkdir -p "$STATE_DIR"

log() {
  local level="$1"; shift
  local msg="$*"
  local ts
  ts="$(date '+%Y-%m-%dT%H:%M:%S%z')"
  echo "$ts [$level] $msg" | tee -a "$LOG_FILE" >/dev/null
}

load_config() {
  NOTIFY_DAYS="$DEFAULT_NOTIFY_DAYS"
  LANG_PREF="$DEFAULT_LANG"
  ICON_WARNING="dialog-warning"
  ICON_INFO="dialog-information"

  if [[ -f "$CONFIG_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONFIG_FILE"
  fi

  NOTIFY_DAYS="${NOTIFY_DAYS:-$DEFAULT_NOTIFY_DAYS}"
  LANG_PREF="${LANG_PREF:-$DEFAULT_LANG}"
  ICON_WARNING="${ICON_WARNING:-dialog-warning}"
  ICON_INFO="${ICON_INFO:-dialog-information}"
}

get_realm_from_ticket() {
  local realm
  realm="$(klist 2>/dev/null | awk '/Default principal:/ {split($3, a, "@"); print a[2]; exit}')"
  if [[ -z "$realm" ]]; then
    realm="$(klist 2>/dev/null | awk '/Default principal:/ {for (i=1;i<=NF;i++) if ($i ~ /@/) {split($i,a,"@"); print a[2]; exit}}')"
  fi
  echo "$realm"
}

realm_to_base_dn() {
  local realm="$1"
  local dn=""
  IFS='.' read -r -a parts <<<"${realm,,}"
  for p in "${parts[@]}"; do
    [[ -n "$dn" ]] && dn+=","
    dn+="dc=$p"
  done
  echo "$dn"
}

filetime_to_unix() {
  local filetime="$1"
  echo $(( filetime / 10000000 - 11644473600 ))
}

get_message() {
  local key="$1"
  local days="${2:-}"
  local lang

  if [[ "$LANG_PREF" == "auto" ]]; then
    lang="${LANG%%_*}"
    lang="${lang:-en}"
  else
    lang="$LANG_PREF"
  fi

  case "$lang" in
    ru)
      case "$key" in
        expired) echo "Ваш пароль уже истёк." ;;
        today) echo "Срок действия пароля истекает сегодня." ;;
        soon) echo "Срок действия пароля истекает через $days дн." ;;
        ok) echo "Пароль действителен. Осталось $days дн." ;;
        error) echo "Не удалось проверить срок действия пароля." ;;
      esac
      ;;
    *)
      case "$key" in
        expired) echo "Your password has already expired." ;;
        today) echo "Your password expires today." ;;
        soon) echo "Your password will expire in $days day(s)." ;;
        ok) echo "Password is valid. $days day(s) remaining." ;;
        error) echo "Failed to check password expiration." ;;
      esac
      ;;
  esac
}

notify_user() {
  local urgency="$1"
  local icon="$2"
  local body="$3"

  notify-send --app-name="$APP_NAME" --urgency="$urgency" --icon="$icon" "$APP_NAME" "$body"
}

main() {
  load_config

  local username realm base_dn user_info pwd_last_set max_pwd_age
  username="$(id -un)"
  realm="$(get_realm_from_ticket)"

  if [[ -z "$realm" ]]; then
    log ERROR "Kerberos ticket not found."
    notify_user critical "$ICON_WARNING" "$(get_message error)"
    exit 1
  fi

  base_dn="$(realm_to_base_dn "$realm")"
  local ldap_server="ldap://${realm,,}"

  log INFO "Checking user '$username' in realm '$realm' using base DN '$base_dn'."

  user_info="$(ldapsearch -LLL -H "$ldap_server" -Y GSSAPI -b "$base_dn" "(sAMAccountName=$username)" dn pwdLastSet 2>/dev/null || true)"
  pwd_last_set="$(awk '/^pwdLastSet:/ {print $2; exit}' <<<"$user_info")"

  if [[ -z "$pwd_last_set" || "$pwd_last_set" == "0" ]]; then
    log ERROR "pwdLastSet missing or zero for user '$username'."
    notify_user critical "$ICON_WARNING" "$(get_message error)"
    exit 1
  fi

  local policy_info
  policy_info="$(ldapsearch -LLL -H "$ldap_server" -Y GSSAPI -b "$base_dn" -s base '(objectClass=*)' maxPwdAge 2>/dev/null || true)"
  max_pwd_age="$(awk '/^maxPwdAge:/ {print $2; exit}' <<<"$policy_info")"

  if [[ -z "$max_pwd_age" ]]; then
    log ERROR "Unable to read maxPwdAge from domain policy."
    notify_user critical "$ICON_WARNING" "$(get_message error)"
    exit 1
  fi

  local pwd_last_set_seconds max_pwd_age_seconds expiry_seconds now days_left
  pwd_last_set_seconds="$(filetime_to_unix "$pwd_last_set")"
  max_pwd_age_seconds=$(( (-1 * max_pwd_age) / 10000000 ))
  expiry_seconds=$(( pwd_last_set_seconds + max_pwd_age_seconds ))
  now="$(date +%s)"
  days_left=$(( (expiry_seconds - now) / 86400 ))

  if (( days_left < 0 )); then
    log WARN "Password expired $((-days_left)) day(s) ago for user '$username'."
    notify_user critical "$ICON_WARNING" "$(get_message expired)"
  elif (( days_left == 0 )); then
    log WARN "Password expires today for user '$username'."
    notify_user critical "$ICON_WARNING" "$(get_message today)"
  elif (( days_left < NOTIFY_DAYS )); then
    log WARN "Password expires in $days_left day(s) for user '$username'. Threshold=$NOTIFY_DAYS."
    notify_user normal "$ICON_WARNING" "$(get_message soon "$days_left")"
  else
    log INFO "Password valid for $days_left day(s). No notification sent."
  fi
}

main "$@"
