#!/usr/bin/env python3
"""통계 그래프 생성 (Matplotlib)

사용법:  graph.py <종류> <출력.png>
종류:    subject_avg  과목별 평균
         grade_dist   학점 분포
         compare      학생별 성적 비교 (총점 상위 10명)
         hist         평균 점수 분포(히스토그램)
입력:    표준입력, 탭으로 구분된 한 줄 = 한 학생 (graph.sh 가 DB에서 조회해 전달)
         id  name  kor  eng  math
"""
import sys

import matplotlib
matplotlib.use("Agg")  # 화면 없이 파일로만 저장 (VM·서버에서도 동작)
import matplotlib.pyplot as plt

from mpl_font import setup_font

GRADES = ["A", "B", "C", "D", "F"]
TOP_N = 10


def get_grade(avg):
    """grade.sh 의 get_grade() 와 같은 기준"""
    if avg >= 90:
        return "A"
    if avg >= 80:
        return "B"
    if avg >= 70:
        return "C"
    if avg >= 60:
        return "D"
    return "F"


def read_students(stream):
    students = []
    for line in stream:
        p = line.rstrip("\n").split("\t")
        if len(p) != 5:
            continue
        kor, eng, math = int(p[2]), int(p[3]), int(p[4])
        total = kor + eng + math
        students.append({
            "id": p[0], "name": p[1], "kor": kor, "eng": eng, "math": math,
            "total": total, "avg": total // 3, "grade": get_grade(total // 3),
        })
    return students


def label_bars(ax, bars, values, offset):
    for bar, v in zip(bars, values):
        ax.text(bar.get_x() + bar.get_width() / 2, v + offset, str(v), ha="center")


def subject_avg(students, fig):
    n = len(students)
    labels = ["KOR", "ENG", "MATH"]
    avgs = [sum(s[k] for s in students) // n for k in ("kor", "eng", "math")]  # 정수 나눗셈
    ax = fig.add_subplot(111)
    bars = ax.bar(labels, avgs, color=["#2f4b7c", "#665191", "#a05195"])
    ax.set_ylim(0, 100)
    ax.set_title("Subject average")
    ax.set_ylabel("Score")
    label_bars(ax, bars, avgs, 1)


def grade_dist(students, fig):
    counts = [sum(1 for s in students if s["grade"] == g) for g in GRADES]
    ax = fig.add_subplot(111)
    bars = ax.bar(GRADES, counts, color="#f95d6a")
    ax.set_title("Grade distribution")
    ax.set_xlabel("Grade")
    ax.set_ylabel("Students")
    ax.set_ylim(0, max(counts) + 1)
    ax.yaxis.get_major_locator().set_params(integer=True)
    label_bars(ax, bars, counts, 0.05)


def compare(students, fig):
    ranked = sorted(students, key=lambda s: (-s["total"], s["id"]))[:TOP_N]
    names = [s["name"] for s in ranked]
    x = list(range(len(ranked)))
    w = 0.26
    ax = fig.add_subplot(111)
    ax.bar([i - w for i in x], [s["kor"] for s in ranked], w, label="KOR", color="#2f4b7c")
    ax.bar(x, [s["eng"] for s in ranked], w, label="ENG", color="#665191")
    ax.bar([i + w for i in x], [s["math"] for s in ranked], w, label="MATH", color="#a05195")
    ax.set_xticks(x)
    ax.set_xticklabels(names, rotation=30, ha="right")
    ax.set_ylim(0, 105)
    ax.set_ylabel("Score")
    title = "Student score comparison"
    if len(students) > TOP_N:
        title += f" (top {TOP_N} of {len(students)} by total)"
    ax.set_title(title)
    # 범례는 막대를 가리지 않도록 그래프 아래에 둔다
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.18), ncol=3, frameon=False)


def hist(students, fig):
    avgs = [s["avg"] for s in students]
    ax = fig.add_subplot(111)
    ax.hist(avgs, bins=list(range(0, 101, 10)), color="#2f4b7c", edgecolor="white")
    ax.set_title("Average score histogram")
    ax.set_xlabel("Average score")
    ax.set_ylabel("Students")
    ax.set_xticks(list(range(0, 101, 10)))
    ax.yaxis.get_major_locator().set_params(integer=True)


GRAPHS = {
    "subject_avg": subject_avg,
    "grade_dist": grade_dist,
    "compare": compare,
    "hist": hist,
}


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in GRAPHS:
        print("Usage: graph.py {%s} <output.png>" % "|".join(GRAPHS), file=sys.stderr)
        return 1
    kind, out = sys.argv[1], sys.argv[2]

    sys.stdin.reconfigure(encoding="utf-8")  # 로케일과 무관하게 한글 입력 처리
    setup_font()
    students = read_students(sys.stdin)
    if not students:
        print("No students.", file=sys.stderr)
        return 2

    fig = plt.figure(figsize=(8, 5))
    GRAPHS[kind](students, fig)
    fig.tight_layout()
    fig.savefig(out, dpi=150, bbox_inches="tight")
    return 0


if __name__ == "__main__":
    sys.exit(main())
