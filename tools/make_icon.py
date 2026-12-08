# 把白底 PNG 做成多尺寸 ICO：去白底(仅从边缘泛洪) -> 只留最大连通块(去掉水印/杂点) -> 裁切留白 -> 输出 ico + png
import sys
from collections import deque
from PIL import Image

src = sys.argv[1]
ico_out = sys.argv[2]
png_out = sys.argv[3]

im = Image.open(src).convert("RGBA")
W, H = im.size
px = im.load()

# 1) 标记"偏白"像素
white = bytearray(W * H)
for y in range(H):
    row = y * W
    for x in range(W):
        r, g, b, a = px[x, y]
        mx = max(r, g, b)
        mn = min(r, g, b)
        if mx >= 244 and (mx - mn) <= 10:
            white[row + x] = 1
        elif mn >= 226 and (mx - mn) <= 26:
            white[row + x] = 1

# 2) 从四条边泛洪，只有与边缘连通的白才算背景（保住图案内部的高光）
bg = bytearray(W * H)
q = deque()
for x in range(W):
    for y in (0, H - 1):
        i = y * W + x
        if white[i] and not bg[i]:
            bg[i] = 1
            q.append((x, y))
for y in range(H):
    for x in (0, W - 1):
        i = y * W + x
        if white[i] and not bg[i]:
            bg[i] = 1
            q.append((x, y))
while q:
    x, y = q.popleft()
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nx, ny = x + dx, y + dy
        if 0 <= nx < W and 0 <= ny < H:
            i = ny * W + nx
            if white[i] and not bg[i]:
                bg[i] = 1
                q.append((nx, ny))

# 3) 前景 = 不是背景；取最大连通块
fg = bytearray(W * H)
for i in range(W * H):
    if not bg[i]:
        fg[i] = 1

seen = bytearray(W * H)
best = None
best_n = 0
for start in range(W * H):
    if not fg[start] or seen[start]:
        continue
    comp = []
    q = deque([start])
    seen[start] = 1
    while q:
        i = q.popleft()
        comp.append(i)
        x, y = i % W, i // W
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < W and 0 <= ny < H:
                j = ny * W + nx
                if fg[j] and not seen[j]:
                    seen[j] = 1
                    q.append(j)
    if len(comp) > best_n:
        best_n = len(comp)
        best = comp

keep = bytearray(W * H)
for i in best:
    keep[i] = 1

# 4) 写 alpha：背景透明，边缘一像素软过渡
out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
op = out.load()
for y in range(H):
    row = y * W
    for x in range(W):
        i = row + x
        r, g, b, a = px[x, y]
        if keep[i]:
            op[x, y] = (r, g, b, 255)
        else:
            # 与前景相邻的背景像素给半透明，抗锯齿
            near = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < W and 0 <= ny < H and keep[ny * W + nx]:
                    near = True
                    break
            if near:
                op[x, y] = (r, g, b, 120)

bbox = out.getbbox()
out = out.crop(bbox)

# 5) 方形画布，四周留 4% 边
w, h = out.size
side = int(max(w, h) * 1.06)
canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
canvas.paste(out, ((side - w) // 2, (side - h) // 2), out)

sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
canvas.resize((512, 512), Image.LANCZOS).save(png_out)
canvas.save(ico_out, format="ICO", sizes=sizes)
print("bbox", bbox, "canvas", side, "->", ico_out)
