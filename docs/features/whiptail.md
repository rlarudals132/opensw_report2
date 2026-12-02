# 박스 형태 화면 (전체 메뉴) — whiptail

브랜치: `feature/whiptail` (`feature/mysql` 위에서 만든다.)

## 왜 쓰는가
숫자를 직접 입력하는 텍스트 메뉴 대신, 방향키로 고르고 입력창·확인창을 띄워서 오입력을 줄이고 사용하기 쉽게 한다.

## 준비
```bash
sudo apt install -y whiptail      # 우분투에는 보통 이미 설치되어 있다
```

## 사용법
- 방향키로 이동, Enter 로 선택, Tab 으로 버튼 이동, Esc 로 뒤로 가기
- 결과 표가 화면보다 길면 방향키·PageUp/PageDown 으로 넘기고 Esc 로 닫는다.
- `whiptail` 이 없거나 터미널이 아닌 곳(파이프 입력, 자동 테스트)에서는 **자동으로 기존 텍스트 메뉴**로 동작한다.
- 텍스트 메뉴를 강제로 쓰려면 `GRADE_UI=text ./grade.sh`

## 동작 방식
`scripts/ui.sh` 가 화면 함수를 제공하고, `grade.sh` 와 이후 기능 스크립트는 `read`/`echo` 대신 이 함수를 쓴다.

| 함수 | 역할 | whiptail 위젯 |
|---|---|---|
| `ui_menu` | 번호 메뉴 (취소하면 `0`) | `--menu` |
| `ui_input` | 한 줄 입력 | `--inputbox` |
| `ui_password` | 숨김 입력 | `--passwordbox` |
| `ui_yesno` | 예/아니오 | `--yesno` |
| `ui_msg` | 짧은 안내·오류 | `--msgbox` |
| `ui_text` | 긴 결과(표) | `--textbox` (긴 경우 `--scrolltext`) |

- 화면은 stderr, 사용자가 고른 값은 stdout 으로 나오게 해서 `choice=$(ui_menu ...)` 처럼 명령 치환 안에서도 화면이 정상으로 보인다.
- 한글 이름·메시지도 UTF-8 로케일에서 정상 표시된다.

## 파일
| 파일 | 설명 |
|---|---|
| `scripts/ui.sh` | 화면 공통 함수 |
| `grade.sh` | 메뉴 1~7 의 입력·출력을 `ui_*` 함수로 변경 |
