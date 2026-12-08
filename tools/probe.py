from PIL import Image
from collections import Counter

paths = [
    ('ball', r'C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\a56cb60c-54f9-4ef8-a141-8747934a8e7a.png'),
    ('snow', r'C:\Users\Administrator\AppData\Local\Doubao\User Data\ClipboardTemp\47f2097f-4524-455b-ba82-4aa42ec71fed.png'),
]
for name, path in paths:
    im = Image.open(path).convert('RGB')
    w, h = im.size
    px = im.load()
    print(name, w, h)
    c = Counter()
    for y in range(int(h * 0.75), h, 3):
        for x in range(0, w, 3):
            r, g, b = px[x, y]
            mx, mn = max(r, g, b), min(r, g, b)
            if mx >= 150:
                c[(mx - mn) // 10 * 10] += 1
    print('  下半身 sat 直方图:', sorted(c.items())[:14])
    # 采样几行
    for y in (int(h*0.92), int(h*0.97)):
        row = []
        for x in range(int(w*0.42), int(w*0.62), 18):
            row.append((x, px[x, y]))
        print('   y=%d' % y, row[:8])
