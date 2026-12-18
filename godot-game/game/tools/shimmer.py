import sys, numpy as np
from PIL import Image
pre = sys.argv[1]
fr = [np.asarray(Image.open(f"{pre}_{i:02d}.png").convert("L"), dtype=np.float32) for i in range(24)]
h = fr[0].shape[0]
# middle band of the screen only (no HUD at top / bottom)
fr = [a[int(h*0.25):int(h*0.75)] for a in fr]
# sparkle = second temporal difference (a steady pan changes pixels smoothly; flicker flips them back and forth)
d2 = [np.abs(fr[i+1] - 0.5*(fr[i] + fr[i+2])) for i in range(len(fr)-2)]
m = np.mean(d2); hot = np.mean([np.mean(x > 12) for x in d2]) * 100
print(f"{pre}: sparkle {m:.2f}  hot px {hot:.2f}%")
