#!/usr/bin/env python3
"""页面背景（#FBFDFF 浅底 + 上下两组很淡的飘带）的生成脚本，只用 Python 标准库。

飘带源文件是同目录的 ribbon-top.svg / ribbon-bottom.svg（与小程序同一份）。

  python3 tools/page-bg/gen_page_bg.py          # 重画 Android / iOS 原生启动图
  python3 tools/page-bg/gen_page_bg.py --dart   # 打印 lib/src/shared/widgets/new_ui.dart 里的飘带数据

飘带改了：先跑 --dart 替换 new_ui.dart 里 _kRibbons 那段，再重画启动图，两边必须一致，
否则冷启动从原生启动图交接到 Flutter 首帧会闪一下。
"""
import os
import re
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
BASE = (0xFB, 0xFD, 0xFF)
DESIGN_W = 375.0
BOTTOM_VIEW = (670.0, 148.0)  # ribbon-bottom.svg 的 viewBox 起点 y 与高
NAMED = {'white': 'FFFFFF'}


def attr(tag, name, default=None):
    m = re.search(r'\b%s="([^"]*)"' % name, tag)
    return m.group(1) if m else default


def color(text):
    return NAMED.get(text, text.lstrip('#')).upper()


def load(name):
    """返回 [(命令列表, 渐变或纯色)]；渐变 = (x1, y1, x2, y2, [(offset, rgb, alpha)])。"""
    svg = open(os.path.join(HERE, name), encoding='utf-8').read()
    grads = {}
    for m in re.finditer(r'<linearGradient ([^>]*)>(.*?)</linearGradient>', svg, re.S):
        stops = [(float(attr(s, 'offset', '0')), color(attr(s, 'stop-color')), float(attr(s, 'stop-opacity', '1')))
                 for s in re.findall(r'<stop[^>]*>', m.group(2))]
        grads[attr(m.group(1), 'id')] = [float(attr(m.group(1), k)) for k in ('x1', 'y1', 'x2', 'y2')] + [stops]
    out = []
    for tag in re.findall(r'<path[^>]*>', svg):
        opacity = float(attr(tag, 'opacity', '1'))
        fill = attr(tag, 'fill')
        ref = re.match(r'url\(#(.*)\)', fill)
        if ref:
            x1, y1, x2, y2, stops = grads[ref.group(1)]
        else:
            x1, y1, x2, y2, stops = 0, 0, 0, 1, [(0.0, color(fill), 1.0), (1.0, color(fill), 1.0)]
        cmds = []
        x = y = 0.0
        for op, args in re.findall(r'([A-Za-z])([^A-Za-z]*)', attr(tag, 'd')):
            n = [float(v) for v in re.findall(r'-?\d*\.?\d+', args)]
            if op == 'H':
                op, n = 'L', [n[0], y]
            elif op == 'V':
                op, n = 'L', [x, n[0]]
            assert op in 'MLCZ' and len(n) == {'M': 2, 'L': 2, 'C': len(n), 'Z': 0}[op] and len(n) % 2 == 0, (op, n)
            for i in range(0, len(n), 6) if op == 'C' else [0]:
                cmds.append((op, n[i:i + 6] if op == 'C' else n))
            if n:
                x, y = n[-2:]
        out.append((cmds, (x1, y1, x2, y2, [(o, c, a * opacity) for o, c, a in stops])))
    return out


def num(v):
    return ('%.3f' % v).rstrip('0').rstrip('.')


def dart():
    print('const List<_Ribbon> _kRibbons = [')
    for name, bottom in (('ribbon-top.svg', False), ('ribbon-bottom.svg', True)):
        for cmds, (x1, y1, x2, y2, stops) in load(name):
            print('  _Ribbon(')
            print('    bottom: %s,' % str(bottom).lower())
            print('    from: Offset(%s, %s),' % (num(x1), num(y1)))
            print('    to: Offset(%s, %s),' % (num(x2), num(y2)))
            print('    colors: [%s],' % ', '.join('Color(0x%02X%s)' % (round(a * 255), c) for _, c, a in stops))
            print('    stops: [%s],' % ', '.join(num(o) for o, _, _ in stops))
            print('    path: [')
            for op, n in cmds:
                if op != 'Z':
                    print('      [%s],' % ', '.join(num(v) for v in n))
            print('    ],')
            print('  ),')
    print('];')


def flatten(cmds):
    pts = []
    for op, n in cmds:
        if op == 'Z':
            continue
        if op != 'C':
            pts.append((n[0], n[1]))
            continue
        x0, y0 = pts[-1]
        for i in range(1, 49):
            t = i / 48.0
            u = 1 - t
            k = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
            pts.append((k[0] * x0 + k[1] * n[0] + k[2] * n[2] + k[3] * n[4],
                        k[0] * y0 + k[1] * n[1] + k[2] * n[3] + k[3] * n[5]))
    return pts


def shade(grad, x, y):
    x1, y1, x2, y2, stops = grad
    dx, dy = x2 - x1, y2 - y1
    t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)
    t = min(1.0, max(0.0, t))
    for (o0, c0, a0), (o1, c1, a1) in zip(stops, stops[1:]):
        if t <= o1 or o1 == stops[-1][0]:
            k = 0.0 if o1 == o0 else min(1.0, max(0.0, (t - o0) / (o1 - o0)))
            rgb = [int(c0[i:i + 2], 16) * (1 - k) + int(c1[i:i + 2], 16) * k for i in (0, 2, 4)]
            return rgb, a0 * (1 - k) + a1 * k
    raise AssertionError


def render(width, height):
    scale = width / DESIGN_W
    shapes = []
    for name, shift in (('ribbon-top.svg', 0.0), ('ribbon-bottom.svg', height / scale - sum(BOTTOM_VIEW))):
        for cmds, grad in load(name):
            pts = [(x, y + shift) for x, y in flatten(cmds)]
            x1, y1, x2, y2, stops = grad
            shapes.append((pts, (x1, y1 + shift, x2, y2 + shift, stops)))
    sub = 3
    raw = bytearray()
    for row in range(height):
        line = [float(v) for v in BASE] * width
        for pts, grad in shapes:
            top = min(p[1] for p in pts) * scale
            low = max(p[1] for p in pts) * scale
            if row + 1 < top or row > low:
                continue
            cover = [0.0] * width
            for s in range(sub):
                y = (row + (s + 0.5) / sub) / scale
                xs = []
                for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
                    if (ay <= y) != (by <= y):
                        xs.append((ax + (y - ay) * (bx - ax) / (by - ay)) * scale)
                xs.sort()
                for a, b in zip(xs[::2], xs[1::2]):
                    a, b = max(0.0, a), min(float(width), b)
                    if b <= a:
                        continue
                    ia, ib = int(a), min(width - 1, int(b))
                    if ia == ib:
                        cover[ia] += (b - a) / sub
                        continue
                    cover[ia] += (ia + 1 - a) / sub
                    cover[ib] += (b - ib) / sub
                    for i in range(ia + 1, ib):
                        cover[i] += 1.0 / sub
            # 渐变几乎都是竖直的，一行内按 16px 一段取色，肉眼无差
            for x0 in range(0, width, 16):
                seg = cover[x0:x0 + 16]
                if not any(seg):
                    continue
                rgb, alpha = shade(grad, (x0 + 8) / scale, (row + 0.5) / scale)
                for i, c in enumerate(seg):
                    if c:
                        k = min(1.0, c) * alpha
                        j = (x0 + i) * 3
                        line[j] += (rgb[0] - line[j]) * k
                        line[j + 1] += (rgb[1] - line[j + 1]) * k
                        line[j + 2] += (rgb[2] - line[j + 2]) * k
        # 行滤波用 Sub：横向几乎不变，压得最小
        px = bytes(int(v + 0.5) for v in line)
        raw.append(1)
        raw += px[:3] + bytes((a - b) & 255 for a, b in zip(px[3:], px))
    return bytes(raw)


def write_png(path, width, height):
    def chunk(kind, data):
        body = kind + data
        return struct.pack('>I', len(data)) + body + struct.pack('>I', zlib.crc32(body))

    data = (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(render(width, height), 9)) + chunk(b'IEND', b''))
    with open(path, 'wb') as f:
        f.write(data)
    print(os.path.relpath(path, ROOT), width, height, len(data))


if __name__ == '__main__':
    if '--dart' in sys.argv:
        dart()
    else:
        ios = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
        jobs = [(os.path.join(ROOT, 'android/app/src/main/res/drawable-nodpi/splash_bg.png'), 828, 1794),
                (os.path.join(ios, 'LaunchImage.png'), 430, 932),
                (os.path.join(ios, 'LaunchImage@2x.png'), 860, 1864),
                (os.path.join(ios, 'LaunchImage@3x.png'), 1290, 2796)]
        import multiprocessing
        procs = [multiprocessing.Process(target=write_png, args=job) for job in jobs]
        for p in procs:
            p.start()
        for p in procs:
            p.join()
        sys.exit(any(p.exitcode for p in procs))
