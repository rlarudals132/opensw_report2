#!/bin/bash
# 메뉴 10) Auto backup schedule  (오픈소스: cron)  — feature/cron 브랜치 (feature/openssl 위에 만든다)
#
# cron 은 정해진 시각에 명령을 자동 실행하는 스케줄러다.
# 이 메뉴는 사용자의 crontab 에 scripts/auto_backup.sh 를 등록·해제하고 상태를 보여 준다.
# 우리가 넣은 줄은 끝에 붙인 표식(CRON_TAG)으로 구분하므로 다른 crontab 항목은 건드리지 않는다.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
source "$SCRIPT_DIR/ui.sh"
source "$SCRIPT_DIR/backup_env.sh" 2>/dev/null || {
    echo "Error: scripts/backup_env.sh is missing. Merge feature/openssl first." >&2
    exit 1
}
umask 077

CRON_TAG="# grade-manager-auto-backup"
JOB_SCRIPT="$SCRIPT_DIR/auto_backup.sh"
LOG_FILE="$BACKUP_DIR/auto_backup.log"

# 우리가 등록한 crontab 줄 (없으면 빈 문자열)
current_entry() {
    crontab -l 2>/dev/null | grep -F "$CRON_TAG"
}

# crontab 에서 우리 줄만 지운다
remove_entry() {
    local rest
    rest=$(crontab -l 2>/dev/null | grep -vF "$CRON_TAG")
    if [ -n "$rest" ]; then
        printf '%s\n' "$rest" | crontab -
    else
        crontab -r 2>/dev/null
    fi
}

# crontab 에 등록: install_entry "<분 시 일 월 요일>"
install_entry() {
    local expr=$1 rest line
    # crontab 에서 % 는 줄바꿈으로 해석되고, 따옴표가 있으면 경로 인용이 깨진다.
    case "$JOB_SCRIPT$LOG_FILE" in
        *%*|*\"*) ui_msg "Error: the project path contains % or a quote character. Move the project and try again."; return 1 ;;
    esac
    mkdir -p "$BACKUP_DIR"    # 로그 파일을 만들 폴더가 없으면 cron 실행이 시작도 못 한다
    line="$expr /bin/bash \"$JOB_SCRIPT\" >> \"$LOG_FILE\" 2>&1 $CRON_TAG"
    rest=$(crontab -l 2>/dev/null | grep -vF "$CRON_TAG")
    {
        [ -n "$rest" ] && printf '%s\n' "$rest"
        printf '%s\n' "$line"
    } | crontab -
}

cron_state() {
    if pgrep -x cron >/dev/null 2>&1; then
        echo "running"
    else
        echo "NOT running (sudo systemctl enable --now cron)"
    fi
}

# 자동 백업용 암호를 정해 KEY_FILE 에 저장한다 (권한 600)
set_password() {
    local pw pw2
    pw=$(ui_password "New backup password (saved in $KEY_FILE)") || return 1
    pw2=$(ui_password "Confirm password") || return 1
    if [ -z "$pw" ]; then
        ui_msg "Error: empty password"; return 1
    fi
    if [ "$pw" != "$pw2" ]; then
        ui_msg "Error: passwords do not match"; return 1
    fi
    printf '%s\n' "$pw" > "$KEY_FILE" && chmod 600 "$KEY_FILE"
    ui_msg "Password saved: $KEY_FILE (mode 600)
Backups made before this change still need their old password."
}

# 1) 자동 백업 켜기
enable_schedule() {
    local sel expr label
    if [ ! -f "$KEY_FILE" ]; then
        ui_msg "No backup password yet. Set one first."
        set_password || return
    fi
    sel=$(ui_menu "Backup interval" "Cancel" \
        1 "Every day at 02:00" \
        2 "Every Sunday at 02:00" \
        3 "Every minute (demo)") || return
    case "$sel" in
        1) expr="0 2 * * *";   label="every day at 02:00" ;;
        2) expr="0 2 * * 0";   label="every Sunday at 02:00" ;;
        3) expr="* * * * *";   label="every minute (demo - disable it after testing)" ;;
        0) return ;;
        *) ui_msg "Invalid choice."; return ;;
    esac
    if install_entry "$expr"; then
        ui_msg "Enabled: $label
Cron service: $(cron_state)"
    else
        ui_msg "Error: failed to update crontab"
    fi
}

# 2) 자동 백업 끄기
disable_schedule() {
    if [ -z "$(current_entry)" ]; then
        ui_msg "Auto backup is not registered."
        return
    fi
    remove_entry
    ui_msg "Disabled: auto backup removed from crontab."
}

# 3) 상태 보기
show_status() {
    local entry perm out files=() f i
    entry=$(current_entry)
    out="Cron service : $(cron_state)"
    out+=$'\n'"Schedule     : ${entry:-(not registered)}"
    if [ -f "$KEY_FILE" ]; then
        perm=$(stat -c %a "$KEY_FILE")
        out+=$'\n'"Password file: $KEY_FILE (mode $perm)"
    else
        out+=$'\n'"Password file: (not set)"
    fi

    out+=$'\n\n'"Latest auto backups:"
    shopt -s nullglob
    files=("$ENC_DIR"/auto_*.sql.enc)
    shopt -u nullglob
    if [ ${#files[@]} -eq 0 ]; then
        out+=$'\n'"  (none yet)"
    else
        for (( i = ${#files[@]} - 1; i >= 0 && i >= ${#files[@]} - 5; i-- )); do
            f=${files[i]}
            out+=$'\n'"  $(basename "$f")"
        done
    fi

    out+=$'\n\n'"Log (last 5 lines):"
    if [ -f "$LOG_FILE" ]; then
        out+=$'\n'"$(tail -n 5 "$LOG_FILE" | sed 's/^/  /')"
    else
        out+=$'\n'"  (no log yet)"
    fi
    ui_text "Auto backup status" "$out"
}

# 4) 지금 한 번 실행해 보기 (cron 없이 같은 스크립트를 직접 실행)
run_now() {
    if [ ! -f "$KEY_FILE" ]; then
        ui_msg "No backup password yet. Set one first."
        set_password || return
    fi
    mkdir -p "$BACKUP_DIR"
    if bash "$JOB_SCRIPT"; then
        ui_msg "Done. $(tail -n 1 "$LOG_FILE")"
    else
        ui_msg "Failed. $(tail -n 1 "$LOG_FILE" 2>/dev/null)"
    fi
}

main() {
    require_cmd crontab "sudo apt install cron" || exit 1
    require_cmd openssl "sudo apt install openssl" || exit 1
    require_cmd mysqldump "sudo apt install mysql-client" || exit 1
    check_db || exit 1

    local choice
    while true; do
        choice=$(ui_menu "Auto backup schedule (cron)" "Back" \
            1 "Enable auto backup" \
            2 "Disable auto backup" \
            3 "Show status" \
            4 "Run backup now" \
            5 "Set backup password") || break
        case "$choice" in
            1) enable_schedule ;;
            2) disable_schedule ;;
            3) show_status ;;
            4) run_now ;;
            5) set_password ;;
            0) break ;;
            *) ui_msg "Invalid choice." ;;
        esac
    done
}

main
