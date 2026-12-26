"""Sklada warstwy z nawierzchnie.py w textures/surfaces.webp (2 x 8 warstw po 1024 px) i textures/dachy_n.webp (dachowka, blacha, papa).
Srednia barwa kazdej warstwy zostaje taka jak dotad, wiec miasto nie zmienia palety. python zloz.py <katalog> <stare surfaces.webp> <katalog textures>"""
import sys, os, numpy as np, cv2
TMP, OLD, OUT = sys.argv[1:4]; N = 1024; old = cv2.imread(OLD); new = old.copy()
KONTRAST = {3: .7, 5: .85}; NASYCENIE = {1: .35, 2: .8, 5: .62}        # plyty chodnikowe sa szare, nie pastelowe
for k in range(16):
    p = os.path.join(TMP, f'L{k}.png')
    if not os.path.exists(p): continue
    a = cv2.imread(p).astype(np.float32); g = a.mean(2, keepdims=True); a = g + (a - g) * NASYCENIE.get(k, 1.0); y, x = k // 2 * N, k % 2 * N; o = old[y:y + N, x:x + N].astype(np.float32); m = a.mean((0, 1)); a = m + (a - m) * KONTRAST.get(k, 1.0); a *= o.mean((0, 1)) / a.mean((0, 1)); a = np.clip(a, 0, 255)
    print(k, 'srednia', o.mean((0, 1)).round()[::-1], 'odchylenie', o.std().round(1), '->', a.std().round(1)); new[y:y + N, x:x + N] = a
cv2.imwrite(os.path.join(OUT, 'surfaces.webp'), new, [cv2.IMWRITE_WEBP_QUALITY, 90])
n = [cv2.resize(cv2.imread(os.path.join(TMP, f'N{k}.png')), (512, 512), interpolation=cv2.INTER_AREA) for k in (10, 12, 11)]; cv2.imwrite(os.path.join(OUT, 'dachy_n.webp'), np.vstack(n), [cv2.IMWRITE_WEBP_QUALITY, 95])
