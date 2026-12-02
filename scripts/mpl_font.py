"""Matplotlib 한글 폰트 설정 (report_pdf.py, graph.py 공용)"""
import sys

import matplotlib.pyplot as plt
from matplotlib import font_manager

FONT_CANDIDATES = [
    "NanumGothic", "Noto Sans CJK KR", "Noto Sans KR",
    "Malgun Gothic", "AppleGothic", "UnDotum", "Baekmuk Gulim",
]


def setup_font():
    """한글이 깨지지 않도록 설치된 한글 폰트를 찾아 적용한다."""
    available = {f.name for f in font_manager.fontManager.ttflist}
    for name in FONT_CANDIDATES:
        if name in available:
            plt.rcParams["font.family"] = name
            break
    else:
        print("Warning: Korean font not found. Names may look broken. "
              "(sudo apt install fonts-nanum)", file=sys.stderr)
    plt.rcParams["axes.unicode_minus"] = False
