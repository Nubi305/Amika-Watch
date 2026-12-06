import sys, importlib.util
W = os.environ["AMIKA_TREE"]; sys.path.insert(0, W + "/amika-brain")
from amika_brain.about_him import about_him as new
spec = importlib.util.spec_from_file_location("amika_brain.about_4c11", "about_4c11.py"); m = importlib.util.module_from_spec(spec); sys.modules[spec.name] = m; spec.loader.exec_module(m); old = m.about_him
T = [("My sister is called Nora.", "His name is Nora."), ("My cat is called Tobin.", "His name is Tobin."), ("The pub is called The Anchor.", "His name is Anchor."), ("I called Tobin yesterday.", "His name is Tobin."),
     ("I'm calling Tobin later.", "His name is Tobin."), ("My boss called me Tobin by mistake.", "His name is Tobin."), ("I'm so-called management now.", "His name is Management."), ("I am what's called a night owl.", "His name is Owl."),
     ("I'm seeing Tobin later.", "His name is Tobin."), ("Tobin rang me.", "His name is Tobin."), ("I'm called in to work tomorrow.", "His name is In."), ("I am called upon to cook.", "His name is Upon."),
     ("I'm called lazy by my sister.", "His name is Lazy."), ("Me and the dog called Biscuit went out.", "His name is Biscuit."), ("I'm the one who called Nora.", "His name is Nora."), ("I am glad she called him Tobin.", "His name is Tobin.")]
for s, f in T: print(f"{s!r:50} new {new(f, s)!r:28} at 4c1116ac {old(f, s)!r}")
