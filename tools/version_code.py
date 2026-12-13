#!/usr/bin/env python3
"""Android sürüm kodu = sürüm adından türetilir: MAJ*1_000_000 + MIN*10_000 + YAMA*100 (3.7.0 → 3070000).

Yerel derleme ile CI aynı kodu üretir; eski 2000+çalıştırma numarası kodlarından her zaman büyüktür.
    python3 tools/version_code.py 3.7.0          # 3070000
    python3 tools/version_code.py --sync         # project.godot sürümünü export_presets.cfg'ye yazar
"""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "godot-program"))


def code(ver: str) -> int:
    nums = [int(x) for x in re.findall(r"\d+", ver)[:3]] + [0, 0, 0]
    return nums[0] * 1_000_000 + nums[1] * 10_000 + nums[2] * 100


def sync():
    pg = open(os.path.join(ROOT, "project.godot")).read()
    ver = re.search(r'^config/version="([^"]+)"', pg, re.M).group(1)
    p = os.path.join(ROOT, "export_presets.cfg")
    s = open(p).read()
    s = re.sub(r"(?m)^version/code=.*$", "version/code=%d" % code(ver), s)
    s = re.sub(r'(?m)^version/name=.*$', 'version/name="%s"' % ver, s)
    open(p, "w").write(s)
    print("export_presets.cfg: %s → %d" % (ver, code(ver)))


if __name__ == "__main__":
    if sys.argv[1:] == ["--sync"]:
        sync()
    else:
        print(code(sys.argv[1]))
