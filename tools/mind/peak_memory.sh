#!/bin/bash
# LLAMA_SERVER=.../llama-server tools/mind/peak_memory.sh MODEL.gguf TAG   (Linux: reads /proc/PID/status)
# A mind's peak memory (mind-up, docs/MIND_UP.md): llama-server b13004 at the phone engine's shape (ctx 4096,
# batch/ubatch 512, one sequence, CPU, 4 threads, no CPU repack as MindLlamaConfig.cpuRepack false, no server prompt
# cache); one chat turn of about 2,430 tokens (made-up words) and a reply of up to 64; prints VmHWM (peak RSS) after
# load and after the turn, then prompt and reply speed. OUT= is where its logs go (default: here).
M=$1; T=$2; P=8197
"${LLAMA_SERVER:?set LLAMA_SERVER to a b13004 llama-server}" -m "$M" -c 4096 -b 512 -ub 512 -np 1 -t 4 --port $P --jinja --no-repack -cram 0 -ctxcp 0 > "${OUT:-.}"/peak_$T.srv 2>&1 &
pid=$!
for i in $(seq 1 600); do curl -s localhost:$P/health | grep -q ok && break; sleep 1; done
grep VmHWM /proc/$pid/status | sed "s/^/$T loaded /"
python3 - $P <<'PY' > "${OUT:-.}"/peak_$T.json
import json,sys,urllib.request,time
words=("I walked by the river after work and the light on the water made me think about my sister. "*120)[:13000]
body={"messages":[{"role":"system","content":"You are a warm friend. Keep replies short."},{"role":"user","content":words+" Anyway, how was your day?"}],"max_tokens":64,"temperature":0,"chat_template_kwargs":{"enable_thinking":False}}
t=time.time()
r=json.load(urllib.request.urlopen(urllib.request.Request(f"http://127.0.0.1:{sys.argv[1]}/v1/chat/completions",json.dumps(body).encode(),{"Content-Type":"application/json"}),timeout=3600))
print(json.dumps({"timings":r.get("timings"),"usage":r.get("usage"),"wall_s":round(time.time()-t,1)}))
PY
grep -E "VmHWM|VmRSS" /proc/$pid/status | tr '\n' ' ' | sed "s/^/$T after /"; echo
kill $pid; wait $pid 2>/dev/null
python3 -c "import json;d=json.load(open('"${OUT:-.}"/peak_$T.json'));t=d['timings'];print('$T prompt',t['prompt_n'],'tok',round(t['prompt_per_second'],1),'t/s; gen',t['predicted_n'],'tok',round(t['predicted_per_second'],2),'t/s')"
