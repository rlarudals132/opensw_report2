#!/bin/bash
# MySQL 초기 설정 스크립트 (조원 각자 1회 실행)
#   1) grade_db 데이터베이스 생성
#   2) 전용 사용자(grade) 생성 및 grade_db 권한 부여 (root 대신 일반 계정 사용)
#   3) students 테이블 생성
#   4) ~/.my.cnf 에 접속 정보 저장 (grade.sh 가 비밀번호 입력 없이 접속)
#
# 사용법: ./scripts/init_db.sh

DB_NAME="grade_db"
DB_USER="grade"
CNF="$HOME/.my.cnf"

if ! command -v mysql >/dev/null 2>&1; then
    echo "mysql is not installed. Run: sudo apt install -y mysql-server" >&2
    exit 1
fi

# 관리자(root) 접속: 이미 만들어 둔 ~/.my.cnf(grade 계정)를 읽지 않도록 --no-defaults 사용
# root 로 실행 중이면 sudo 없이, 아니면 sudo mysql (auth_socket 방식)
if [ "$EUID" -eq 0 ]; then
    ADMIN_MYSQL=(mysql --no-defaults)
else
    ADMIN_MYSQL=(sudo mysql --no-defaults)
fi

read -r -s -p "Password for MySQL user '$DB_USER' (new password): " pw
echo
# SQL 문자열에 그대로 들어가므로 안전한 문자만 허용
if ! [[ "$pw" =~ ^[A-Za-z0-9_@#%+=.-]{4,}$ ]]; then
    echo "Error: use 4+ chars from A-Z a-z 0-9 _ @ # % + = . -" >&2
    exit 1
fi

"${ADMIN_MYSQL[@]}" <<EOF || { echo "MySQL setup failed." >&2; exit 1; }
CREATE DATABASE IF NOT EXISTS $DB_NAME;
CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$pw';
ALTER USER '$DB_USER'@'localhost' IDENTIFIED BY '$pw';
GRANT ALL PRIVILEGES ON $DB_NAME.* TO '$DB_USER'@'localhost';
FLUSH PRIVILEGES;
USE $DB_NAME;
CREATE TABLE IF NOT EXISTS students (
    id   CHAR(8) PRIMARY KEY,
    name VARCHAR(20) NOT NULL,
    kor  INT NOT NULL,
    eng  INT NOT NULL,
    math INT NOT NULL,
    CHECK (kor  BETWEEN 0 AND 100),
    CHECK (eng  BETWEEN 0 AND 100),
    CHECK (math BETWEEN 0 AND 100)
);
EOF

# 기존 ~/.my.cnf 가 있으면 백업 후 새로 작성
if [ -f "$CNF" ]; then
    cp "$CNF" "$CNF.bak"
    echo "Existing $CNF backed up to $CNF.bak"
fi
umask 077
cat > "$CNF" <<EOF
[client]
user=$DB_USER
password=$pw
EOF
chmod 600 "$CNF"

if mysql -N -B "$DB_NAME" -e "SELECT COUNT(*) FROM students;" >/dev/null 2>&1; then
    echo "OK: $DB_NAME.students is ready. Next: ./grade.sh data/students.csv"
else
    echo "Warning: setup finished but connection test failed." >&2
    exit 1
fi
