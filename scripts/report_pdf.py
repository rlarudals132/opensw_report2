#!/usr/bin/env python3
"""성적표 PDF 생성 (Matplotlib)

사용법:  report_pdf.py <출력.pdf> [날짜]
입력:    표준입력, 탭으로 구분된 한 줄 = 한 학생 (grade.sh 의 save_report 가 전달)
         rank  id  name  kor  eng  math  total  avg  grade

만들어지는 PDF (A4)
  - 순위표: 학생이 많으면 여러 페이지로 나눔
  - 요약 페이지: 과목별 평균 그래프, 학점 분포 그래프
"""
import sys

import matplotlib
matplotlib.use("Agg")  # 화면 없이 파일로만 저장 (VM·서버에서도 동작)
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages

from mpl_font import setup_font  # 한글 폰트 설정은 그래프 스크립트와 공용

A4 = (8.27, 11.69)
ROWS_PER_PAGE = 25
GRADES = ["A", "B", "C", "D", "F"]


def read_rows(stream):
    rows = []
    for line in stream:
        parts = line.rstrip("\n").split("\t")
        if len(parts) != 9:
            continue
        rows.append(parts)
    return rows


def table_pages(pdf, rows, today):
    header = ["Rank", "ID", "Name", "KOR", "ENG", "MATH", "Total", "Avg", "Grade"]
    chunks = [rows[i:i + ROWS_PER_PAGE] for i in range(0, len(rows), ROWS_PER_PAGE)]
    total_pages = len(chunks)
    for page, chunk in enumerate(chunks, start=1):
        fig = plt.figure(figsize=A4)
        fig.suptitle(f"Grade Report ({today})", fontsize=18, y=0.95)
        ax = fig.add_axes([0.07, 0.08, 0.86, 0.80])
        ax.axis("off")
        table = ax.table(cellText=chunk, colLabels=header,
                         loc="upper center", cellLoc="center")
        table.auto_set_font_size(False)
        table.set_fontsize(10)
        table.scale(1, 1.6)
        for col in range(len(header)):
            cell = table[0, col]
            cell.set_facecolor("#2f4b7c")
            cell.set_text_props(color="white", weight="bold")
        for r in range(1, len(chunk) + 1):
            if r % 2 == 0:
                for col in range(len(header)):
                    table[r, col].set_facecolor("#eef2f8")
        fig.text(0.5, 0.04, f"Page {page} / {total_pages + 1}", ha="center", fontsize=9)
        pdf.savefig(fig)
        plt.close(fig)
    return total_pages


def summary_page(pdf, rows, today, page_no, total_pages):
    n = len(rows)
    fig = plt.figure(figsize=A4)
    fig.suptitle(f"Summary ({today})", fontsize=18, y=0.95)

    # 과목별 평균: grade.sh 와 같은 정수 나눗셈(소수점 버림)
    labels = ["KOR", "ENG", "MATH"]
    avgs = [sum(int(r[i]) for r in rows) // n for i in (3, 4, 5)]
    ax1 = fig.add_axes([0.12, 0.57, 0.76, 0.28])
    bars = ax1.bar(labels, avgs, color=["#2f4b7c", "#665191", "#a05195"])
    ax1.set_ylim(0, 100)
    ax1.set_title("Subject average")
    ax1.set_ylabel("Score")
    for bar, v in zip(bars, avgs):
        ax1.text(bar.get_x() + bar.get_width() / 2, v + 1, str(v), ha="center")

    # 학점 분포
    counts = [sum(1 for r in rows if r[8] == g) for g in GRADES]
    ax2 = fig.add_axes([0.12, 0.17, 0.76, 0.28])
    bars = ax2.bar(GRADES, counts, color="#f95d6a")
    ax2.set_title("Grade distribution")
    ax2.set_ylabel("Students")
    ax2.set_ylim(0, max(counts) + 1)
    ax2.yaxis.get_major_locator().set_params(integer=True)
    for bar, v in zip(bars, counts):
        ax2.text(bar.get_x() + bar.get_width() / 2, v + 0.05, str(v), ha="center")

    fig.text(0.5, 0.09, f"Total students: {n}", ha="center", fontsize=11)
    fig.text(0.5, 0.04, f"Page {page_no} / {total_pages}", ha="center", fontsize=9)
    pdf.savefig(fig)
    plt.close(fig)


def empty_page(pdf, today):
    fig = plt.figure(figsize=A4)
    fig.suptitle(f"Grade Report ({today})", fontsize=18, y=0.95)
    fig.text(0.5, 0.5, "No students.", ha="center", fontsize=14)
    pdf.savefig(fig)
    plt.close(fig)


def main():
    if len(sys.argv) < 2:
        print("Usage: report_pdf.py <output.pdf> [date]", file=sys.stderr)
        return 1
    out = sys.argv[1]
    today = sys.argv[2] if len(sys.argv) > 2 else ""

    sys.stdin.reconfigure(encoding="utf-8")  # 로케일과 무관하게 한글 입력 처리
    setup_font()
    rows = read_rows(sys.stdin)

    with PdfPages(out) as pdf:
        if not rows:
            empty_page(pdf, today)
        else:
            pages = table_pages(pdf, rows, today)
            summary_page(pdf, rows, today, pages + 1, pages + 1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
