#!/bin/bash
# 메뉴 9) Backup & Restore  (오픈소스: OpenSSL)  — feature/openssl 브랜치
#
# 흐름: mysqldump 로 DB 백업(.sql) -> OpenSSL(AES-256)로 암호화(.enc) -> 필요 시 복호화 후 복원
#   backups/grade_날짜_시간.sql              백업 원본 (암호화하면 삭제 권장)
#   backups/encrypted/grade_….sql.enc        암호화된 백업
#   backups/encrypted/auto_….sql.enc         (feature/cron 이 만드는 자동 백업도 같은 폴더에 쌓이므로 여기서 복원할 수 있다)
# 암호는 명령어 인자에 적지 않고 입력받아 파일 디스크립터(-pass fd:3)로 전달한다.

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
source "$SCRIPT_DIR/ui.sh"
source "$SCRIPT_DIR/backup_env.sh"   # BACKUP_DIR, ENC_DIR, OPENSSL_OPTS
umask 077   # 백업 파일은 본인만 읽을 수 있게 만든다

# 폴더 안의 파일을 메뉴로 보여 주고 하나 고르게 한다. 선택한 경로는 PICKED 에 담는다.
pick_file() {
    local dir=$1 pattern=$2 prompt=$3
    local files=() items=() i choice
    shopt -s nullglob
    files=("$dir"/$pattern)
    shopt -u nullglob
    if [ ${#files[@]} -eq 0 ]; then
        ui_msg "No backup files in $dir"
        return 1
    fi
    for i in "${!files[@]}"; do
        items+=("$(( i + 1 ))" "$(basename "${files[i]}")")
    done
    choice=$(ui_menu "$prompt" "Cancel" "${items[@]}") || return 1
    [ "$choice" = "0" ] && return 1                      # 취소
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || [ "$choice" -lt 1 ] || [ "$choice" -gt ${#files[@]} ]; then
        ui_msg "Invalid choice."
        return 1
    fi
    PICKED="${files[choice-1]}"
}

# 1) 백업 만들기
create_backup() {
    local file
    mkdir -p "$BACKUP_DIR"
    file="$BACKUP_DIR/grade_$(date +%Y%m%d_%H%M%S).sql"
    if mysqldump --no-tablespaces --single-transaction "$DB_NAME" students > "$file"; then
        ui_msg "Saved: $file"
    else
        rm -f "$file"
        ui_msg "Error: backup failed"
    fi
}

# 2) 백업 암호화
encrypt_backup() {
    local src dst pw pw2
    pick_file "$BACKUP_DIR" "*.sql" "Select backup to encrypt" || return
    src=$PICKED
    pw=$(ui_password "Password") || return
    pw2=$(ui_password "Confirm password") || return
    if [ -z "$pw" ]; then
        ui_msg "Error: empty password"; return
    fi
    if [ "$pw" != "$pw2" ]; then
        ui_msg "Error: passwords do not match"; return
    fi

    mkdir -p "$ENC_DIR"
    dst="$ENC_DIR/$(basename "$src").enc"
    if ! openssl "${OPENSSL_OPTS[@]}" -in "$src" -out "$dst" -pass fd:3 3<<< "$pw"; then
        rm -f "$dst"
        ui_msg "Error: encryption failed"; return
    fi
    # 암호화가 정상인지 바로 복호화해서 확인한다
    if ! openssl "${OPENSSL_OPTS[@]}" -d -in "$dst" -pass fd:3 3<<< "$pw" 2>/dev/null | head -c 200 | grep -q "MySQL dump"; then
        rm -f "$dst"
        ui_msg "Error: verification failed, encrypted file removed"; return
    fi
    ui_msg "Encrypted: $dst"

    if ui_yesno "Delete the unencrypted backup?"; then
        rm -f "$src"
        ui_msg "Deleted: $(basename "$src")"
    fi
}

# 3) 암호화된 백업 복원
restore_backup() {
    local src pw tmp
    pick_file "$ENC_DIR" "*.enc" "Select backup to restore" || return
    src=$PICKED
    pw=$(ui_password "Password") || return

    tmp=$(mktemp)
    # 암호가 틀리면 복호화가 실패하거나, 성공해도 SQL 덤프 형태가 아니라서 걸러진다
    if ! openssl "${OPENSSL_OPTS[@]}" -d -in "$src" -out "$tmp" -pass fd:3 3<<< "$pw" 2>/dev/null \
       || ! grep -q "MySQL dump" "$tmp"; then
        rm -f "$tmp"
        ui_msg "Error: wrong password or corrupted file"; return
    fi

    if ui_yesno "This will replace the current students table. Continue?"; then
        if mysql "$DB_NAME" < "$tmp"; then
            ui_msg "Restored: $(basename "$src") ($(db "SELECT COUNT(*) FROM students;") students)"
        else
            ui_msg "Error: restore failed"
        fi
    else
        ui_msg "Canceled."
    fi
    rm -f "$tmp"
}

main() {
    require_cmd openssl "sudo apt install openssl" || exit 1
    require_cmd mysqldump "sudo apt install mysql-client" || exit 1
    check_db || exit 1

    local choice
    while true; do
        choice=$(ui_menu "Backup & Restore" "Back" \
            1 "Create backup" \
            2 "Encrypt backup" \
            3 "Restore backup") || break
        case "$choice" in
            1) create_backup ;;
            2) encrypt_backup ;;
            3) restore_backup ;;
            0) break ;;
            *) ui_msg "Invalid choice." ;;
        esac
    done
}

main
