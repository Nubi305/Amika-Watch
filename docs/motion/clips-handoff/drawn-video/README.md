# The drawn-stage video, made again

Work in an empty folder outside the repo with `out/` in it. `REPO` is this repository, `STANDIN` is her-3d's stand-in
(`.vrm`, not in the repo), `reply30.wav` comes from `../rec.py`. Python needs numpy, Pillow and what `tools/live3d` needs.

1. `bash make.sh new $REPO/AmikaCore new`, and `bash make.sh c3 <worktree at 7b971b613>/AmikaCore`.
2. `new/.build/release/drawn talk manifest.json ../reply30.json reply30.wav out/new.1.json 1` (the last number is the seed); the same with `c3`.
3. `python pic.py` draws the still figure (`out/base.png`); `python video.py LEFT.json RIGHT.json reply30.wav OUT.mp4`; `NEAR=1` for waist up.
4. `python follow.py reply30.wav` prints the numbers, from seeds 1 7 42 1234 98765 and 11 to 15 of both.
5. Idle cost: `valgrind --tool=callgrind new/.build/release/drawn idle manifest.json` (540,000 frames).

`manifest.json` is a made-up painted pack in the stand-in's proportions: no art, no measurement of her look.
