"""Copy staged PC outputs (uploads/.../props-kit/out/<id>/) into renders/<id>_painted.png + <id>.json"""
import os, shutil, json
SRC = '/mnt/user-data/uploads/______CLAUDE______/props-kit/out'; DST = '/mnt/project-files/human-citizen/props-kit/renders'
n = 0
for pid in sorted(os.listdir(SRC)):
    p, j = f'{SRC}/{pid}/{pid}_painted.png', f'{SRC}/{pid}/info.json'
    if os.path.exists(p) and os.path.exists(j):
        shutil.copyfile(p, f'{DST}/{pid}_painted.png'); shutil.copyfile(j, f'{DST}/{pid}.json'); n += 1
print('collected', n)
