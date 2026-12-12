"""Python's forms on my values: python3 forms_py.py <worktree> <in json [text]> <out json>."""
import json, sys
sys.path.insert(0, sys.argv[1] + "/amika-brain")
from amika_brain import forms
texts = json.load(open(sys.argv[2]))
json.dump({t: {"normalize": forms.normalize(t), "forms": sorted(set(forms.forms(t)))} for t in texts}, open(sys.argv[3], "w"), sort_keys=True, ensure_ascii=False)
