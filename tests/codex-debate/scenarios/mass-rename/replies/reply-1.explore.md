1. No file of the tip still has the old name: `git grep -n -w fetch_rows` at the tip prints nothing.
2. `core/db.py:4` defines `load_rows` with the same parameters and the same default as before.
3. All 360 files in `modules/` import the new name in line 2, for example `modules/m001.py:2`, and each of their 8 functions calls it.

I looked for the name only. I did not compare the lines of the excluded files one by one.
