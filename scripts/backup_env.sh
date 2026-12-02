#!/bin/bash
# 백업 기능(OpenSSL 수동 백업, cron 자동 백업)이 함께 쓰는 경로·설정.
# scripts/common.sh 를 먼저 source 한 뒤에 source 한다. (ROOT_DIR 을 사용)

BACKUP_DIR="$ROOT_DIR/backups"
ENC_DIR="$BACKUP_DIR/encrypted"
KEY_FILE="${GRADE_KEY_FILE:-$HOME/.grade_backup_key}"         # 자동 백업용 암호 파일 (권한 600, 저장소 밖)
OPENSSL_OPTS=(enc -aes-256-cbc -pbkdf2 -iter 100000 -salt)
