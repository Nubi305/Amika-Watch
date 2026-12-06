from run import *
ls = ["Don't call me Kevin.", "Never call me Susan.", "Please don't call me Anna.", "Nobody should call me Dave.", "They used to call me Linda.", "The vet said call me Tom.", "Tell him to call me Kevin.",
      "Call me Will, would you.", "Call me Mark, I mean it.", "call me love", "call me queen.", "call me love, when you can", "ok call me chad", "call me winter, I'll be back by then", "call me else I'll worry",
      "don't call me kevin, call me kev", "call me kev", "call me kev not kevin", "not kevin, call me kev please", "call me will. no wait, call me bill", "call me see", "call me my", "call me america"]
for l in ls: print(f"  {l!r:50} now {name(M, l)[0] or '-':10} lead {name(L, l)[0] or '-'}")
