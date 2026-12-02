# 통계 그래프와 PDF 성적표 (메뉴 4, 8) — Matplotlib

브랜치: `feature/matplotlib` (`feature/whiptail` 위에서 만든다.)

## 왜 쓰는가
텍스트 성적표(`report_날짜.txt`)는 숫자만 나열돼서 분포를 한눈에 보기 어렵고, 프린트·제출용으로도 부족하다.
Matplotlib 으로 그래프(PNG)와 PDF 성적표를 만들어 결과를 시각화한다.

## 준비
```bash
sudo apt install -y python3-matplotlib fonts-nanum     # Matplotlib + 한글 폰트
```
폰트가 없으면 한글 이름이 네모로 깨진다.

## 사용법
- 메뉴 **4) Save report**: `report_날짜.txt` 와 함께 `report_날짜.pdf` 를 만든다. (순위표는 25명씩 페이지 분할, 마지막에 과목 평균·학점 분포 그래프)
- 메뉴 **8) Statistics graph**: `reports/graphs/` 에 PNG 4종 생성
  1. 과목별 평균
  2. 학점 분포
  3. 학생별 점수 비교 (총점 상위 10명)
  4. 평균 점수 히스토그램 (10점 구간)

## 동작 방식
```
Bash (MySQL 조회) → 탭 구분 텍스트(stdin) → Python(Matplotlib) → PNG / PDF
```
- `matplotlib.use("Agg")`: 화면 없이 파일로만 저장하므로 서버·VM 에서도 된다.
- PDF 는 `PdfPages` 로 여러 페이지를 한 파일에 담는다.
- 성적 계산은 `grade.sh` 와 같은 기준(평균 = 총점 / 3 정수, A~F)을 쓴다. 메뉴 4 는 TXT 와 PDF 가 **같은 데이터**에서 나오므로 항상 일치한다.
- `mpl_font.py` 가 설치된 한글 폰트(NanumGothic 등)를 찾아 적용한다.
- 메뉴 8 은 `scripts/features.d/08_graph.conf` 로 등록돼서 이 브랜치를 합치면 메뉴에 나타난다.

## 한계
- 학생이 많으면 학생별 비교 그래프는 상위 10명만 그린다.
- PDF 순위표는 25명씩 끊어서 여러 페이지가 된다.

## 파일
| 파일 | 설명 |
|---|---|
| `scripts/graph.sh`, `graph.py` | 메뉴 8: 그래프 4종 |
| `scripts/report_pdf.py` | 메뉴 4: PDF 성적표 |
| `scripts/mpl_font.py` | 한글 폰트 설정 (공용) |
| `scripts/features.d/08_graph.conf` | 메뉴 8 등록 |
| `grade.sh` | 메뉴 4 에서 PDF 생성 호출 추가 |
