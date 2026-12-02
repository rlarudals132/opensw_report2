#!/bin/bash
# cron 이 주기적으로 실행하는 비대화형 백업 스크립트  (오픈소스: cron + OpenSSL)
#
# - DB 를 덤프하면서 곧바로 OpenSSL 로 암호화한다. 평문 .sql 파일이 디스크에 남지 않는다.
# - cron 은 암호를 물어볼 수 없으므로 KEY_FILE(~/.grade_backup_key, 권한 600)에서 읽는다.
# - 결과는 backups/auto_backup.log 에 남기고, 오래된 자동 백업은 KEEP 개만 남기고 지운다.
# 등록·해제는 scripts/schedule.sh (메뉴 10)에서 한다.

# cron 은 PATH 가 매우 짧으므로 직접 지정한다.
export PATH=/usr/local/bin:/usr/bin:/bin
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
source "$SCRIPT_DIR/backup_env.sh" 2>/dev/null || {
    echo "Error: scripts/backup_env.sh is missing. Merge feature/openssl first." >&2
    exit 1
}
umask 077

KEEP=${GRADE_BACKUP_KEEP:-7}
LOG_FILE="$BACKUP_DIR/auto_backup.log"

log() {
    printf '%s %s\n' "$(date '+%F %T')" "$*" >> "$LOG_FILE"
}

# 자동 백업 파일은 이름의 시각 순서대로 정렬되므로 앞쪽이 가장 오래된 것이다.
prune_old() {
    local files=() count i
    shopt -s nullglob
    files=("$ENC_DIR"/auto_*.sql.enc)
    shopt -u nullglob
    count=${#files[@]}
    for (( i = 0; i < count - KEEP; i++ )); do
        rm -f "${files[i]}"
        log "PRUNE $(basename "${files[i]}")"
    done
}

main() {
    local out tmp status
    mkdir -p "$ENC_DIR"

    if [ ! -r "$KEY_FILE" ]; then
        log "ERROR key file not found: $KEY_FILE (set it in menu 10)"
        exit 1
    fi
    if ! command -v mysqldump >/dev/null 2>&1 || ! command -v openssl >/dev/null 2>&1; then
        log "ERROR mysqldump or openssl is not installed"
        exit 1
    fi

    out="$ENC_DIR/auto_$(date +%Y%m%d_%H%M%S).sql.enc"
    tmp="$out.part"          # 끝까지 성공했을 때만 정식 이름으로 바꾼다

    mysqldump --no-tablespaces --single-transaction "$DB_NAME" students 2>> "$LOG_FILE" \
        | openssl "${OPENSSL_OPTS[@]}" -out "$tmp" -pass "file:$KEY_FILE" 2>> "$LOG_FILE"
    status=("${PIPESTATUS[@]}")
    if [ "${status[0]}" -ne 0 ] || [ "${status[1]}" -ne 0 ]; then
        rm -f "$tmp"
        log "ERROR backup failed (mysqldump=${status[0]}, openssl=${status[1]})"
        exit 1
    fi

    # 바로 복호화해서 정상적인 덤프인지 확인한다 (수동 백업과 같은 방식)
    if ! openssl "${OPENSSL_OPTS[@]}" -d -in "$tmp" -pass "file:$KEY_FILE" 2>/dev/null \
         | head -c 200 | grep -q "MySQL dump"; then
        rm -f "$tmp"
        log "ERROR verification failed, backup discarded"
        exit 1
    fi

    mv "$tmp" "$out"
    log "OK $(basename "$out") ($(stat -c %s "$out") bytes)"
    prune_old
}

main
