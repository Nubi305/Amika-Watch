Round 17 scripts (made-up text only). They need a checkout of parity-guard 4c1116ac and memory.py as it was before
cc219285 beside them:

    git show 17df1ce7:amika-brain/amika_brain/memory.py > memory_17df.py
    python3 ../round16/gen.py lines.json
    AMIKA_TREE=<checkout> python3 harness.py lines.json out.json   # old store re-keyed against a store always new
    AMIKA_TREE=<checkout> python3 t1.py; python3 t2.py             # the targeted cases (17-1 to 17-5)
    AMIKA_TREE=<checkout> python3 gen_stores.py; python3 gen_cap.py   # old stores and Python's dumps after the re-key
    AMIKA_TREE=<checkout> python3 gen_swift.py; python3 t3.py      # rows for the Swift tests; abort, odd rows, cost
