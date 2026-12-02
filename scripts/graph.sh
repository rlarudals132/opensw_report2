#!/bin/bash
# 메뉴 8) Statistics graph  (오픈소스: Matplotlib)
#
# 흐름: Bash 가 MySQL 에서 데이터 조회 -> Python(graph.py)에 전달 -> Matplotlib 이 PNG 생성
# 결과 파일: reports/graphs/*.png

source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
source "$SCRIPT_DIR/ui.sh"

OUT_DIR="$ROOT_DIR/reports/graphs"

# 그래프 하나 만들기: make_graph <종류> <파일명>
make_graph() {
    local kind=$1 out="$OUT_DIR/$2"
    local data
    data=$(db "SELECT id,name,kor,eng,math FROM students ORDER BY id;")
    if [ -z "$data" ]; then
        ui_msg "No students."
        return
    fi
    mkdir -p "$OUT_DIR"
    if python3 "$SCRIPT_DIR/graph.py" "$kind" "$out" <<< "$data"; then
        open_image "$out"
        ui_msg "Saved: $out"
    else
        ui_msg "Error: failed to create graph"
    fi
}

# 화면이 있는 환경이면 이미지를 바로 연다 (없으면 경로만 안내)
open_image() {
    if { [ -n "$DISPLAY" ] || [ -n "$WAYLAND_DISPLAY" ]; } && command -v xdg-open >/dev/null 2>&1; then
        xdg-open "$1" >/dev/null 2>&1 &
    fi
}

main() {
    if ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import matplotlib' 2>/dev/null; then
        echo "Error: matplotlib is not installed (sudo apt install python3-matplotlib fonts-nanum)" >&2
        exit 1
    fi
    require_cmd mysql "sudo apt install mysql-server" || exit 1
    check_db || exit 1

    local choice
    while true; do
        choice=$(ui_menu "Statistics graph" "Back" \
            1 "Subject average graph" \
            2 "Grade distribution graph" \
            3 "Student score comparison" \
            4 "Score histogram") || break
        case "$choice" in
            1) make_graph subject_avg subject_average.png ;;
            2) make_graph grade_dist grade_distribution.png ;;
            3) make_graph compare student_comparison.png ;;
            4) make_graph hist score_histogram.png ;;
            0) break ;;
            *) ui_msg "Invalid choice." ;;
        esac
    done
}

main
