#!/bin/bash
# 화면(UI) 공통 함수 — 오픈소스: whiptail
#
# whiptail 이 설치돼 있고 터미널에서 실행 중이면 박스 형태의 메뉴·입력창을 쓰고,
# 그렇지 않으면(whiptail 없음, 파이프 입력, 자동 테스트 등) 기존 텍스트 방식으로 동작한다.
# `GRADE_UI=text ./grade.sh` 처럼 실행하면 whiptail 이 있어도 텍스트 방식을 쓴다.
#
# 모든 함수는 결과 값을 stdout 으로 내보내고, 화면 그리기는 stderr 로 보낸다.
# 그래서 choice=$(ui_menu ...) 처럼 명령 치환 안에서 써도 화면이 깨지지 않는다.

UI_MODE=text
if [ "${GRADE_UI:-auto}" != "text" ] && command -v whiptail >/dev/null 2>&1 \
   && [ -t 0 ] && [ -t 1 ]; then
    UI_MODE=whiptail
fi
UI_TITLE="Grade Manager Plus"

# whiptail 호출 공통.
# 3>&1 1>&2 2>&3 : 화면은 stderr 로, 사용자가 고른 값은 stdout 으로 나오게 맞바꾼다.
_wt() {
    whiptail --title "$UI_TITLE" "$@" 3>&1 1>&2 2>&3
}

# 터미널 크기에 맞춘 상자 크기 -> UI_ROWS, UI_COLS
_ui_size() {
    local r c
    r=$(tput lines 2>/dev/null) || r=24
    c=$(tput cols 2>/dev/null) || c=80
    UI_ROWS=$(( r - 2 ));  [ "$UI_ROWS" -gt 30 ] && UI_ROWS=30
    UI_COLS=$(( c - 6 ));  [ "$UI_COLS" -gt 78 ] && UI_COLS=78
    [ "$UI_ROWS" -lt 12 ] && UI_ROWS=12
    [ "$UI_COLS" -lt 40 ] && UI_COLS=40
}

# ui_menu <제목> <취소 버튼 이름> <번호> <설명> [<번호> <설명> ...]
#   고른 번호를 출력한다. 취소(ESC 포함)하면 0 을 출력한다.
#   텍스트 방식에서 입력이 끝나면(EOF) 실패(1)로 끝난다.
ui_menu() {
    local title=$1 cancel=$2; shift 2
    local n=$(( $# / 2 )) choice h w
    if [ "$UI_MODE" = whiptail ]; then
        _ui_size
        h=$(( n + 8 )); [ "$h" -gt "$UI_ROWS" ] && h=$UI_ROWS
        w=64;           [ "$w" -gt "$UI_COLS" ] && w=$UI_COLS
        choice=$(_wt --cancel-button "$cancel" --menu "$title" "$h" "$w" $(( h - 8 )) "$@") || choice=0
        echo "$choice"
    else
        {
            echo "============ $title ============"
            while [ $# -gt 0 ]; do echo "$1) $2"; shift 2; done
            echo "0) $cancel"
            echo "======================================="
        } >&2
        read -r -p "Select> " choice || return 1
        echo "$choice"
    fi
}

# ui_input <안내 문구> [기본값]  : 한 줄 입력. 취소하면 실패(1)
ui_input() {
    local prompt=$1 default=${2:-} v
    if [ "$UI_MODE" = whiptail ]; then
        v=$(_wt --inputbox "$prompt" 9 60 "$default") || return 1
    else
        read -r -p "$prompt: " v || return 1
    fi
    printf '%s' "$v"
}

# ui_password <안내 문구>  : 화면에 보이지 않는 입력. 취소하면 실패(1)
ui_password() {
    local prompt=$1 v
    if [ "$UI_MODE" = whiptail ]; then
        v=$(_wt --passwordbox "$prompt" 9 60) || return 1
    else
        read -r -s -p "$prompt: " v || return 1
        echo >&2
    fi
    printf '%s' "$v"
}

# ui_yesno <질문>  : 예(0) / 아니오(1)
ui_yesno() {
    local yn
    if [ "$UI_MODE" = whiptail ]; then
        _wt --yesno "$1" 0 0
    else
        read -r -p "$1 (y/n): " yn || return 1
        [ "$yn" = "y" ]
    fi
}

# ui_msg <내용>  : 짧은 안내·오류 메시지 (확인 버튼)
ui_msg() {
    if [ "$UI_MODE" = whiptail ]; then
        _wt --msgbox "$1" 0 0
    else
        printf '%s\n' "$1"
    fi
}

# ui_text <제목> <내용>  : 긴 결과(표 등). whiptail 에서는 스크롤 가능한 창으로 보여 준다.
ui_text() {
    local title=$1 text=$2 f lines h
    if [ "$UI_MODE" = whiptail ]; then
        _ui_size
        f=$(mktemp)
        printf '%s\n' "$text" > "$f"
        lines=$(wc -l < "$f")
        h=$(( lines + 6 ))
        if [ "$h" -gt "$UI_ROWS" ]; then
            # 화면보다 길면 스크롤 창: 방향키·PageUp/PageDown 으로 넘기고 Esc 나 Tab+Enter 로 닫는다.
            h=$UI_ROWS
            whiptail --title "$title" --scrolltext --textbox "$f" "$h" "$UI_COLS" 3>&1 1>&2 2>&3
        else
            whiptail --title "$title" --textbox "$f" "$h" "$UI_COLS" 3>&1 1>&2 2>&3
        fi
        rm -f "$f"
    else
        printf '%s\n' "$text"
    fi
}
