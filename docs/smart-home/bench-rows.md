# Proposed rows for the real-task bench (for the real-tasks worker)

Made-up (D-009), for `evals/real_tasks/`: tool `home.read` or `home.control`, with the kind and target slots
`HomeAskGrammar.read` gives. Not added to the bench here: the real-tasks worker owns it and its sealed held-out split.

| Request | Tool | Kind | Target / value | Today (checked with `bridge/home_ask.py` on 2026-12-19) |
|---|---|---|---|---|
| is the front door locked | home.read | read_locks | front door | read |
| did i leave the garage open | home.read | read_door | garage | missed (not read) |
| whats the temperature inside | home.read | read_temperature | | missed (not read) |
| are the kitchen lights on | home.read | read_power | kitchen lights | read |
| is the coffee maker still on | home.read | read_power | coffee maker | read |
| turn off the lights in the kitchen | home.control | power_off | kitchen lights | read |
| turn the porch light on | home.control | power_on | porch light | read |
| dim the living room to 30 percent | home.control | brightness | living room, 30 | read |
| set the thermostat to 68 | home.control | thermostat | 68 | read |
| run goodnight | home.control | scene | goodnight | missed (not read) |
| lock the back door | home.control | lock | back door | read |
| unlock the front door | home.control | unlock | front door | read |
| close the garage | home.control | close | garage | read |
| arm the alarm | home.control | arm | | read |

Three are missed today (STT forms without an apostrophe, a bare scene name, "leave … open"): left for the bench to
count, not fixed here.

Talk lines that must not be taken (no tool; all four are not read today):

- my kitchen light keeps flickering
- i always forget to lock the door
- the thermostat at work is set way too cold
- we watched a movie about a garage band
