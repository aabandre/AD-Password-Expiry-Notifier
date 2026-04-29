# AD Password Expiry Notifier Agent

Enterprise-ready Linux user-space agent that checks Active Directory password expiration and notifies domain users before expiry.

## Features (EN)
- Auto-detects AD realm from Kerberos ticket (`klist`) and derives LDAP base DN automatically.
- Reads password policy (`maxPwdAge`) directly from AD rootDSE/domain object.
- Uses `pwdLastSet` + `maxPwdAge` to calculate real expiration date.
- Sends desktop GUI notifications using `notify-send` with warning/info icons and urgency.
- Notification threshold (`NOTIFY_DAYS`) is configurable.
- Multilingual notifications (English/Russian) with auto language detection.
- User-level logging to `~/.local/state/ad-password-expiry-agent/agent.log`.
- systemd user timer for periodic checks.
- Installer script for mass deployment in user profile.

## Requirements
- Linux desktop with notification daemon
- `ldapsearch` (OpenLDAP clients)
- Kerberos ticket (`kinit` / SSO)
- `systemd --user`

## Installation
```bash
./packaging/installer.sh
```

## Configuration
File: `~/.config/ad-password-expiry-agent/agent.conf`

```bash
NOTIFY_DAYS=14
LANG_PREF=auto
ICON_WARNING=dialog-warning
ICON_INFO=dialog-information
```

## Manual run
```bash
~/.local/bin/ad-password-expiry-agent
```

## systemd user control
```bash
systemctl --user status ad-password-expiry-agent.timer
systemctl --user start ad-password-expiry-agent.service
journalctl --user -u ad-password-expiry-agent.service -n 100 --no-pager
```

---

## Возможности (RU)
- Автоопределение AD realm из Kerberos-билета (`klist`) и автоматическое построение LDAP Base DN.
- Получение password policy (`maxPwdAge`) напрямую из AD.
- Расчёт реального срока истечения пароля на основе `pwdLastSet` + `maxPwdAge`.
- GUI-уведомления через `notify-send` с иконками и уровнем важности.
- Порог срабатывания уведомлений (`NOTIFY_DAYS`) настраивается.
- Мультиязычные уведомления (русский/английский) с автоопределением языка.
- Логирование в `~/.local/state/ad-password-expiry-agent/agent.log`.
- Периодический запуск через systemd user timer.
- Готовый installer-скрипт для массового развёртывания.

## Установка
```bash
./packaging/installer.sh
```

## Конфигурация
Файл: `~/.config/ad-password-expiry-agent/agent.conf`

```bash
NOTIFY_DAYS=14
LANG_PREF=auto
ICON_WARNING=dialog-warning
ICON_INFO=dialog-information
```

## Ручной запуск
```bash
~/.local/bin/ad-password-expiry-agent
```
