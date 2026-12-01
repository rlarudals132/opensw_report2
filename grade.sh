#!/bin/bash
# 학번: 2500013 김경민
# 오픈소스 리눅스 과제

# ---------- 전역 데이터 ----------
ids=()
names=()
kors=()
engs=()
maths=()
declare -A id_exists
data_file=""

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

load_file() {
    local file=$1
    local id name kor eng math
    local first=1
    while IFS=, read -r id name kor eng math || [ -n "$id" ]; do
        if [ "$first" -eq 1 ]; then      # 헤더 건너뛰기
            first=0
            continue
        fi
        math=${math%$'\r'}               # CRLF 대비
        [ -z "$id" ] && continue         # 빈 줄 무시
        ids+=("$id")
        names+=("$name")
        kors+=("$kor")
        engs+=("$eng")
        maths+=("$math")
        id_exists["$id"]=1
    done < "$file"
}

print_menu() {
    echo "============ Grade Manager ============"
    echo "1) List all scores"
    echo "2) Search student"
    echo "3) Subject statistics"
    echo "4) Save report"
    echo "5) Add student"
    echo "0) Exit"
    echo "======================================="
}

ROW_FMT="%-10s %-10s %4s %4s %4s %6s %4s %6s\n"

print_header() {
    printf "$ROW_FMT" "ID" "Name" "KOR" "ENG" "MATH" "Total" "Avg" "Grade"
}

print_row() {
    local i=$1
    local total=$(( kors[i] + engs[i] + maths[i] ))
    local avg=$(( total / 3 ))
    local grade
    grade=$(get_grade "$avg")
    printf "$ROW_FMT" "${ids[i]}" "${names[i]}" "${kors[i]}" "${engs[i]}" "${maths[i]}" "$total" "$avg" "$grade"
}

# ---------- [1] 전체 성적 조회 ----------
list_all() {
    local i
    print_header
    for (( i=0; i<${#ids[@]}; i++ )); do
        print_row "$i"
    done
    echo "Total students: ${#ids[@]}"
}

# ---------- [2] 학생 검색 ----------
search_student() {
    local target i found=0
    read -r -p "Name to search: " target
    for (( i=0; i<${#ids[@]}; i++ )); do
        if [ "${names[i]}" == "$target" ]; then
            [ "$found" -eq 0 ] && print_header
            print_row "$i"
            found=1
        fi
    done
    [ "$found" -eq 0 ] && echo "No result: $target"
}

# ---------- [3] 과목별 통계 ----------
subject_stats() {
    local sel label i score
    local -n arr
    read -r -p "Select subject (1:KOR 2:ENG 3:MATH): " sel
    case "$sel" in
        1) label="KOR";  arr=kors ;;
        2) label="ENG";  arr=engs ;;
        3) label="MATH"; arr=maths ;;
        *) echo "Invalid subject."; return ;;
    esac

    local n=${#arr[@]}
    if [ "$n" -eq 0 ]; then
        echo "[$label] Avg: 0 Max: 0 () Min: 0 ()"
        return
    fi

    local sum=0 max=${arr[0]} min=${arr[0]} max_i=0 min_i=0
    for (( i=0; i<n; i++ )); do
        score=${arr[i]}
        sum=$(( sum + score ))
        if [ "$score" -gt "$max" ]; then max=$score; max_i=$i; fi   # 동점이면 먼저 나온 학생 유지
        if [ "$score" -lt "$min" ]; then min=$score; min_i=$i; fi
    done
    echo "[$label] Avg: $(( sum / n )) Max: $max (${names[max_i]}) Min: $min (${names[min_i]})"
}

# ---------- [4] 성적표 저장 ----------
save_report() {
    local today outfile i total avg grade rank=0
    local r_total r_id r_name r_avg r_grade
    declare -A dist=([A]=0 [B]=0 [C]=0 [D]=0 [F]=0)
    today=$(date +%F)
    outfile="report_${today}.txt"

    {
        echo "===== Grade Report (${today}) ====="
        echo "Rank ID Name Total Avg Grade"
        for (( i=0; i<${#ids[@]}; i++ )); do
            total=$(( kors[i] + engs[i] + maths[i] ))
            avg=$(( total / 3 ))
            grade=$(get_grade "$avg")
            echo "$total ${ids[i]} ${names[i]} $avg $grade"
        done | sort -k1,1nr -k2,2n | while read -r r_total r_id r_name r_avg r_grade; do
            rank=$(( rank + 1 ))
            echo "$rank $r_id $r_name $r_total $r_avg $r_grade"
        done

        for (( i=0; i<${#ids[@]}; i++ )); do
            avg=$(( (kors[i] + engs[i] + maths[i]) / 3 ))
            grade=$(get_grade "$avg")
            dist[$grade]=$(( dist[$grade] + 1 ))
        done
        echo "----- Grade Distribution -----"
        for grade in A B C D F; do
            echo "$grade: ${dist[$grade]}"
        done	
        echo "Total students: ${#ids[@]}"
    } > "$outfile"

    echo "Saved: $outfile"
}

# ---------- [5] 학생 추가 ----------
add_student() {
    local id name kor eng math s
    read -r -p "ID (8 digits): " id
    if ! [[ "$id" =~ ^[0-9]{8}$ ]]; then
        echo "Error: ID must be 8 digits"; return
    fi
    if [ -n "${id_exists[$id]}" ]; then
        echo "Error: ID already exists"; return
    fi
    read -r -p "Name: " name
    read -r -p "KOR: " kor
    read -r -p "ENG: " eng
    read -r -p "MATH: " math
    for s in "$kor" "$eng" "$math"; do
        if ! [[ "$s" =~ ^[0-9]+$ ]] || [ $(( 10#$s )) -gt 100 ]; then
            echo "Error: scores must be integers between 0 and 100"; return
        fi
    done
    kor=$(( 10#$kor )); eng=$(( 10#$eng )); math=$(( 10#$math ))

    ids+=("$id"); names+=("$name"); kors+=("$kor"); engs+=("$eng"); maths+=("$math")
    id_exists["$id"]=1
    # 파일 끝에 개행이 없으면 먼저 추가
    [ -n "$(tail -c 1 "$data_file")" ] && echo >> "$data_file"
    echo "$id,$name,$kor,$eng,$math" >> "$data_file"
    echo "Added: $name"
}

# ---------- 메인 ----------
main() {
    trap on_exit SIGINT

    if [ $# -ne 1 ]; then
        echo "Usage: ./grade.sh <parameter_file>" >&2
        exit 1
    fi
    if [ ! -f "$1" ]; then
        echo "Error: file not found: $1" >&2
        exit 2
    fi
    data_file=$1
    load_file "$data_file"

    local choice
    while true; do
        print_menu
        read -r -p "Select> " choice || on_exit
        case "$choice" in
            1) list_all ;;
            2) search_student ;;
            3) subject_stats ;;
            4) save_report ;;
            5) add_student ;;
            0) on_exit ;;
            *) echo "Invalid choice." ;;
        esac
    done
}

main "$@"

