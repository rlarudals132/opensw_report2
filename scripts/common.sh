#!/bin/bash
# 기능 스크립트 공통 설정 — 각 스크립트가 `source` 해서 사용한다.
# 접속 정보(사용자·비밀번호)는 ~/.my.cnf 에서 읽는다. (scripts/init_db.sh 가 작성)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"   # scripts/ 폴더
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"                      # 저장소 최상위
DB_NAME="grade_db"

# 쿼리 실행: -N 헤더 제외, -B 탭으로 구분된 출력 (한 줄 = 한 행)
db() {
    mysql -N -B "$DB_NAME" -e "$1"
}

# grade.sh 의 get_grade() 와 같은 기준
get_grade() {
    local avg=$1
    if [ "$avg" -ge 90 ]; then echo "A"
    elif [ "$avg" -ge 80 ]; then echo "B"
    elif [ "$avg" -ge 70 ]; then echo "C"
    elif [ "$avg" -ge 60 ]; then echo "D"
    else echo "F"
    fi
}

# 필요한 명령이 있는지 확인: require_cmd <명령> <설치 안내>
require_cmd() {
    if ! command -v "$1" >/dev/null 2>&1; then
        echo "Error: '$1' is not installed ($2)" >&2
        return 1
    fi
}

# DB 접속과 students 테이블 확인
check_db() {
    if ! db "SELECT 1 FROM students LIMIT 1;" >/dev/null 2>&1; then
        echo "Error: cannot use table '$DB_NAME.students'. Run scripts/init_db.sh first." >&2
        return 1
    fi
}
