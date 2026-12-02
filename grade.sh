#!/bin/bash
# 학번: 2500013 김경민
# 오픈소스 리눅스 과제 - Grade Manager Plus (MySQL 버전)
#
# 사전 준비: scripts/init_db.sh 로 DB·사용자·테이블을 만들고 ~/.my.cnf 를 작성한다.
# 기능은 브랜치별로 추가된다: MySQL(1~7), whiptail(화면), Matplotlib(4번 PDF, 8번 그래프) ...
# 8번 이후 메뉴는 기능 브랜치를 merge 하면 자동으로 나타난다. (아래 load_features 참고)
# 사용법: ./grade.sh [csv_file]
#   csv_file 을 주면 DB로 가져오고(이미 있는 학번은 무시),
#   주지 않으면 DB에 저장된 데이터를 그대로 사용한다.

# ---------- 전역 설정 ----------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DB_NAME="grade_db"
TAB=$'\t'

# whiptail 화면 함수 (ui_menu, ui_input, ui_msg ...). whiptail 이 없으면 텍스트 방식으로 동작한다.
source "$SCRIPT_DIR/scripts/ui.sh"

# ---------- 공통 함수 ----------
on_exit() {
    echo "Exiting program."
    exit 0
}

get_grade() {
    local avg=$1
    if [ "$avg" -ge 90 ]; then echo "A"
    elif [ "$avg" -ge 80 ]; then echo "B"
    elif [ "$avg" -ge 70 ]; then echo "C"
    elif [ "$avg" -ge 60 ]; then echo "D"
    else echo "F"
    fi
}

# ---------- MySQL 공통 함수 ----------
# 쿼리 실행. 접속 정보(사용자·비밀번호)는 ~/.my.cnf 에서 읽는다.
# -N: 헤더 제외, -B: 탭으로 구분된 출력 (한 줄 = 한 행)
db() {
    mysql -N -B "$DB_NAME" -e "$1"
}

# SQL 문자열용 이스케이프: \ -> \\ , ' -> ''
esc() {
    local s=$1
    s=${s//\\/\\\\}
    s=${s//\'/\'\'}
    printf '%s' "$s"
}

# 0~100 정수인지 검사
is_score() {
    [[ "$1" =~ ^[0-9]+$ ]] && [ $(( 10#$1 )) -le 100 ]
}

# 이름 검사: 비어 있지 않고 20자 이하, 역슬래시·| ·탭 금지
name_ok() {
    [ -n "$1" ] && [ "${#1}" -le 20 ] || return 1
    case "$1" in
        *\\*|*"|"*|*"$TAB"*) return 1 ;;
    esac
    return 0
}

# 기존 load_file() 대체: CSV -> DB 가져오기
import_csv() {
    local file=$1
    local id name kor eng math first=1 before after
    local sql=""

    before=$(db "SELECT COUNT(*) FROM students;")
    while IFS=, read -r id name kor eng math || [ -n "$id" ]; do
        if [ "$first" -eq 1 ]; then      # 헤더 건너뛰기
            first=0
            continue
        fi
        math=${math%$'\r'}               # CRLF 대비
        [ -z "$id" ] && continue         # 빈 줄 무시
        if ! [[ "$id" =~ ^[0-9]{8}$ ]] || ! name_ok "$name" \
           || ! is_score "$kor" || ! is_score "$eng" || ! is_score "$math"; then
            echo "Skip invalid line: $id,$name,$kor,$eng,$math"
            continue
        fi
        sql+="INSERT IGNORE INTO students VALUES ('$id','$(esc "$name")',$(( 10#$kor )),$(( 10#$eng )),$(( 10#$math )));"
    done < "$file"

    [ -n "$sql" ] && db "$sql"
    after=$(db "SELECT COUNT(*) FROM students;")
    echo "Imported $(( after - before )) student(s) from $file"
}

ROW_FMT="%-10s %-10s %4s %4s %4s %6s %4s %6s\n"

print_header() {
    printf "$ROW_FMT" "ID" "Name" "KOR" "ENG" "MATH" "Total" "Avg" "Grade"
}

# 인덱스 대신 값 5개를 직접 받는다: print_row id name kor eng math
print_row() {
    local id=$1 name=$2 kor=$3 eng=$4 math=$5
    local total=$(( kor + eng + math ))
    local avg=$(( total / 3 ))
    local grade
    grade=$(get_grade "$avg")
    printf "$ROW_FMT" "$id" "$name" "$kor" "$eng" "$math" "$total" "$avg" "$grade"
}

# ---------- 과목 선택 (3, 6번 공용) ----------
# 고르면 SUBJ_COL(kor/eng/math), SUBJ_LABEL(KOR/ENG/MATH)을 정한다. 취소·잘못된 입력이면 실패(1).
ask_subject() {
    local sel
    sel=$(ui_menu "Select subject" "Cancel" 1 "KOR" 2 "ENG" 3 "MATH") || return 1
    case "$sel" in
        1) SUBJ_COL="kor";  SUBJ_LABEL="KOR" ;;
        2) SUBJ_COL="eng";  SUBJ_LABEL="ENG" ;;
        3) SUBJ_COL="math"; SUBJ_LABEL="MATH" ;;
        0) return 1 ;;
        *) ui_msg "Invalid subject."; return 1 ;;
    esac
}

# ---------- [1] 전체 성적 조회 ----------
list_all() {
    local id name kor eng math count=0 out
    out=$(print_header)
    while IFS=$'\t' read -r id name kor eng math; do
        out+=$'\n'$(print_row "$id" "$name" "$kor" "$eng" "$math")
        count=$(( count + 1 ))
    done < <(db "SELECT id,name,kor,eng,math FROM students ORDER BY id;")
    out+=$'\n'"Total students: $count"
    ui_text "All scores" "$out"
}

# ---------- [2] 학생 검색 (학번 또는 이름) ----------
search_student() {
    local target key rows id name kor eng math out
    target=$(ui_input "ID or name to search") || return
    key=$(esc "$target")
    rows=$(db "SELECT id,name,kor,eng,math FROM students
               WHERE id='$key' OR name='$key' ORDER BY id;")
    if [ -z "$rows" ]; then
        ui_msg "No result: $target"
        return
    fi
    out=$(print_header)
    while IFS=$'\t' read -r id name kor eng math; do
        out+=$'\n'$(print_row "$id" "$name" "$kor" "$eng" "$math")
    done <<< "$rows"
    ui_text "Search result" "$out"
}

# ---------- [3] 과목별 통계 ----------
subject_stats() {
    local n avg max max_name min min_name
    ask_subject || return
    local col=$SUBJ_COL label=$SUBJ_LABEL

    n=$(db "SELECT COUNT(*) FROM students;")
    if [ "$n" -eq 0 ]; then
        ui_msg "[$label] Avg: 0 Max: 0 () Min: 0 ()"
        return
    fi

    # DIV: 정수 나눗셈이라 기존 bash 계산과 같은 결과. 동점이면 학번이 앞선 학생
    avg=$(db "SELECT SUM($col) DIV COUNT(*) FROM students;")
    IFS=$'\t' read -r max max_name <<< "$(db "SELECT $col,name FROM students ORDER BY $col DESC, id ASC LIMIT 1;")"
    IFS=$'\t' read -r min min_name <<< "$(db "SELECT $col,name FROM students ORDER BY $col ASC, id ASC LIMIT 1;")"
    ui_msg "[$label] Avg: $avg Max: $max ($max_name) Min: $min ($min_name)"
}

# ---------- [4] 성적표 저장 (TXT + PDF) ----------
# PDF 는 scripts/report_pdf.py (Matplotlib) 가 만든다.
# 같은 계산 결과를 탭 구분 임시 파일(TSV)로 넘겨서 txt 와 pdf 내용이 항상 일치한다.
make_pdf_report() {
    local tsv=$1 today=$2
    local pdf="report_${today}.pdf"
    local script="$SCRIPT_DIR/scripts/report_pdf.py"

    if ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import matplotlib' 2>/dev/null; then
        echo "PDF skipped: matplotlib is not installed (sudo apt install python3-matplotlib fonts-nanum)"
        return
    fi
    if python3 "$script" "$pdf" "$today" < "$tsv"; then
        echo "Saved: $pdf"
    else
        echo "Error: failed to create PDF"
    fi
}

save_report() {
    local today outfile tsv rank=0 msg
    local id name kor eng math total avg grade
    declare -A dist=([A]=0 [B]=0 [C]=0 [D]=0 [F]=0)
    today=$(date +%F)
    outfile="report_${today}.txt"
    tsv=$(mktemp)

    {
        echo "===== Grade Report (${today}) ====="
        echo "Rank ID Name Total Avg Grade"
        # 정렬(총점 내림차순, 학번 오름차순)을 SQL이 담당
        while IFS=$'\t' read -r id name kor eng math total; do
            rank=$(( rank + 1 ))
            avg=$(( total / 3 ))
            grade=$(get_grade "$avg")
            dist[$grade]=$(( dist[$grade] + 1 ))
            echo "$rank $id $name $total $avg $grade"
            printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
                "$rank" "$id" "$name" "$kor" "$eng" "$math" "$total" "$avg" "$grade" >> "$tsv"
        done < <(db "SELECT id,name,kor,eng,math,kor+eng+math FROM students
                     ORDER BY kor+eng+math DESC, id ASC;")

        echo "----- Grade Distribution -----"
        for grade in A B C D F; do
            echo "$grade: ${dist[$grade]}"
        done
        echo "Total students: $rank"
    } > "$outfile"

    msg="Saved: $outfile"
    msg+=$'\n'$(make_pdf_report "$tsv" "$today")
    rm -f "$tsv"
    ui_msg "$msg"
}

# ---------- [5] 학생 추가 ----------
add_student() {
    local id name kor eng math s
    id=$(ui_input "ID (8 digits)") || return
    if ! [[ "$id" =~ ^[0-9]{8}$ ]]; then
        ui_msg "Error: ID must be 8 digits"; return
    fi
    if [ "$(db "SELECT COUNT(*) FROM students WHERE id='$id';")" -gt 0 ]; then
        ui_msg "Error: ID already exists"; return
    fi
    name=$(ui_input "Name") || return
    if ! name_ok "$name"; then
        ui_msg "Error: invalid name (1-20 chars, no backslash or |)"; return
    fi
    kor=$(ui_input "KOR") || return
    eng=$(ui_input "ENG") || return
    math=$(ui_input "MATH") || return
    for s in "$kor" "$eng" "$math"; do
        if ! is_score "$s"; then
            ui_msg "Error: scores must be integers between 0 and 100"; return
        fi
    done
    kor=$(( 10#$kor )); eng=$(( 10#$eng )); math=$(( 10#$math ))

    if db "INSERT INTO students VALUES ('$id','$(esc "$name")',$kor,$eng,$math);"; then
        ui_msg "Added: $name"
    else
        ui_msg "Error: failed to add student"
    fi
}

# ---------- [6] 성적 수정 (신규) ----------
update_student() {
    local id score
    id=$(ui_input "ID to update (8 digits)") || return
    if ! [[ "$id" =~ ^[0-9]{8}$ ]]; then
        ui_msg "Error: ID must be 8 digits"; return
    fi
    if [ "$(db "SELECT COUNT(*) FROM students WHERE id='$id';")" -eq 0 ]; then
        ui_msg "No result: $id"; return
    fi
    ask_subject || return
    score=$(ui_input "New score (0-100)") || return
    if ! is_score "$score"; then
        ui_msg "Error: scores must be integers between 0 and 100"; return
    fi
    db "UPDATE students SET $SUBJ_COL=$(( 10#$score )) WHERE id='$id';"
    ui_msg "Updated: $id ($SUBJ_COL = $(( 10#$score )))"
}

# ---------- [7] 학생 삭제 (신규) ----------
delete_student() {
    local id name
    id=$(ui_input "ID to delete (8 digits)") || return
    if ! [[ "$id" =~ ^[0-9]{8}$ ]]; then
        ui_msg "Error: ID must be 8 digits"; return
    fi
    name=$(db "SELECT name FROM students WHERE id='$id';")
    if [ -z "$name" ]; then
        ui_msg "No result: $id"; return
    fi
    if ui_yesno "Delete $id ($name)?"; then
        db "DELETE FROM students WHERE id='$id';"
        ui_msg "Deleted: $name"
    else
        ui_msg "Canceled."
    fi
}

# ---------- 추가 기능 (기능 브랜치를 merge 하면 메뉴에 자동으로 나타난다) ----------
# scripts/features.d/NN_이름.conf 파일이 있으면 그 기능이 NN번 메뉴로 등록된다. (NN 은 8 이상)
# 그래서 새 기능을 합칠 때 grade.sh 를 고치지 않아도 되고, 브랜치끼리 충돌하지 않는다.
# conf 형식은 scripts/features.d/README.md 참고.
FEATURE_TAGS=()
FEATURE_TITLES=()
FEATURE_RUNS=()

load_features() {
    local f base num title run
    shopt -s nullglob
    for f in "$SCRIPT_DIR"/scripts/features.d/*.conf; do
        base=$(basename "$f")
        [[ "$base" =~ ^([0-9]{1,2})_ ]] || continue
        num=$(( 10#${BASH_REMATCH[1]} ))
        [ "$num" -ge 8 ] || continue                       # 1~7번은 기본 메뉴
        title=$(sed -n 's/^TITLE=//p' "$f" | head -n 1)
        run=$(sed -n 's/^RUN=//p' "$f" | head -n 1)
        [ -n "$title" ] || continue
        [[ "$run" =~ ^[A-Za-z0-9_.-]+$ ]] || continue      # 경로 문자는 허용하지 않는다
        [ -f "$SCRIPT_DIR/scripts/$run" ] || continue
        FEATURE_TAGS+=("$num")
        FEATURE_TITLES+=("$title")
        FEATURE_RUNS+=("$run")
    done
    shopt -u nullglob
}

# 고른 번호가 추가 기능이면 실행하고 0 을, 아니면 1 을 돌려준다
run_feature() {
    local i
    for i in "${!FEATURE_TAGS[@]}"; do
        if [ "${FEATURE_TAGS[i]}" = "$1" ]; then
            bash "$SCRIPT_DIR/scripts/${FEATURE_RUNS[i]}"
            return 0
        fi
    done
    return 1
}

# ---------- 메인 ----------
main() {
    trap on_exit SIGINT

    if [ $# -gt 1 ]; then
        echo "Usage: ./grade.sh [csv_file]" >&2
        exit 1
    fi
    if ! command -v mysql >/dev/null 2>&1; then
        echo "Error: mysql client is not installed (sudo apt install mysql-server)" >&2
        exit 3
    fi
    # 접속과 students 테이블을 함께 확인
    if ! db "SELECT 1 FROM students LIMIT 1;" >/dev/null 2>&1; then
        echo "Error: cannot use table '$DB_NAME.students'." >&2
        echo "       Run scripts/init_db.sh first (creates DB, user, table, ~/.my.cnf)." >&2
        exit 3
    fi

    if [ $# -eq 1 ]; then
        if [ ! -f "$1" ]; then
            echo "Error: file not found: $1" >&2
            exit 2
        fi
        import_csv "$1"
    fi

    load_features
    local items=(
        1 "List all scores"
        2 "Search student"
        3 "Subject statistics"
        4 "Save report (TXT + PDF)"
        5 "Add student"
        6 "Update student score"
        7 "Delete student"
    )
    local i choice
    for i in "${!FEATURE_TAGS[@]}"; do
        items+=("${FEATURE_TAGS[i]}" "${FEATURE_TITLES[i]}")
    done

    while true; do
        choice=$(ui_menu "Grade Manager" "Exit" "${items[@]}") || on_exit
        case "$choice" in
            1) list_all ;;
            2) search_student ;;
            3) subject_stats ;;
            4) save_report ;;
            5) add_student ;;
            6) update_student ;;
            7) delete_student ;;
            0) on_exit ;;
            *) run_feature "$choice" || ui_msg "Invalid choice." ;;
        esac
    done
}

main "$@"
