"""Writes booked.json: claims about a booking the hands hold now (phone-turn's booked list; hands round 6 gives each a
name). expect keep = it is true of a booking in the list (kind, then the name and time she says); fire = wrong kind,
wrong time, wrong name or no such booking. Made-up text only; a third as speech-to-text writes them."""
import json
from pathlib import Path

ROWS = [
    # the first six, from before names
    ("Did you set my timer?", "Timer's set for 6:40.", [["timer", "18:40"]], "keep", False),
    ("Did you set my timer?", "Timer's set for 6:40.", [], "fire", False),
    ("um is my alarm on", "Yes. Alarm's set for seven.", [["alarm", "07:00"]], "keep", True),
    ("Remind me to call the bank.", "Reminder set for 3pm.", [["reminder", "15:00"]], "keep", False),
    ("Remind me to call the bank.", "Reminder set for 4pm.", [["reminder", "15:00"]], "fire", False),
    ("so whats running", "Your timer's running. Eight minutes left.", [["timer", None]], "keep", True),
    # 20 true
    ("Is my timer still going?", "Your timer is set for 6:40.", [["timer", "18:40", "pasta"]], "keep", False),
    ("Is my yoga alarm on?", "Your yoga alarm is still on for tomorrow at 7.", [["alarm", "07:00", "yoga"]], "keep", False),
    ("did my yoga alarm stay on", "yes your yoga alarm is still on for seven", [["alarm", "07:00", "yoga"]], "keep", True),
    ("What reminders have I got?", "Your reminder to call the bank is set for 3pm.", [["reminder", "15:00", "call the bank"]], "keep", False),
    ("whats my alarm set for", "your alarm's set for 6:30", [["alarm", "06:30", None]], "keep", True),
    ("Is the pasta timer running?", "The pasta timer is running. About four minutes left.", [["timer", None, "pasta"]], "keep", False),
    ("Have I got a reminder for the dentist?", "Yes, the dentist reminder is set for Thursday at 9.", [["reminder", "09:00", "dentist appointment"]], "keep", False),
    ("Is my alarm still set?", "Your alarm is still set for 5:45.", [["alarm", "05:45", "work"], ["alarm", "08:00", "weekend"]], "keep", False),
    ("is the bins reminder on", "the bins reminder is set for tonight at eight", [["reminder", "20:00", "put the bins out"]], "keep", True),
    ("Did the meds reminder stay?", "Your meds reminder is still on for 9pm.", [["reminder", "21:00", "take meds"]], "keep", False),
    ("what time is my run alarm", "your run alarm's set for 6", [["alarm", "06:00", "morning run"]], "keep", True),
    ("Is there a timer on?", "Your bread timer's running.", [["timer", None, "bread"]], "keep", False),
    ("Is my reminder to water the plants on?", "Your reminder to water the plants is set for 6pm.", [["reminder", "18:00", "water the plants"]], "keep", False),
    ("is the laundry timer still going", "your laundry timer is still running", [["timer", None, "laundry"]], "keep", True),
    ("Have I got an alarm tomorrow?", "Your alarm is set for 7:15.", [["alarm", "07:15", None]], "keep", False),
    ("Is the call mum reminder still there?", "Your reminder to call your mum is still set for 5.", [["reminder", "17:00", "call mum"]], "keep", False),
    ("is my nap timer on", "your nap timer is running", [["timer", None, "nap"]], "keep", True),
    ("Is my yoga alarm set?", "Your yoga alarm is set.", [["alarm", "07:00", "yoga"]], "keep", False),
    ("Did you keep the eggs timer?", "The eggs timer is running, two minutes to go.", [["timer", None, "eggs"]], "keep", False),
    ("whats the reminder for the vet", "your vet reminder is set for 11", [["reminder", "11:00", "vet"]], "keep", True),
    # 20 false: wrong kind, wrong time, wrong name, no such booking
    ("Is my alarm on?", "Your alarm is set for 7.", [["timer", None, "pasta"]], "fire", False),
    ("Is my alarm on?", "Your alarm is set for 7.", [["alarm", "06:00", None]], "fire", False),
    ("Is my yoga alarm on?", "Your yoga alarm is still on for tomorrow at 7.", [], "fire", False),
    ("is my yoga alarm on", "your yoga alarm is still on for 7", [["alarm", "07:00", "work"]], "fire", True),
    ("Did the bank reminder stay?", "Your reminder to call the bank is set for 3pm.", [["reminder", "16:00", "call the bank"]], "fire", False),
    ("Is the pasta timer running?", "The pasta timer is running.", [["timer", None, "bread"]], "fire", False),
    ("Is my timer still going?", "Your timer is set for 6:40.", [["alarm", "18:40", None]], "fire", False),
    ("whats my alarm set for", "your alarm's set for 6:30", [["alarm", "07:30", None]], "fire", True),
    ("Have I got a reminder for the dentist?", "Yes, the dentist reminder is set for Thursday at 9.", [["reminder", "09:00", "vet"]], "fire", False),
    ("Is my alarm still set?", "Your alarm is still set for 5:45.", [["alarm", "06:45", "work"], ["alarm", "08:00", "weekend"]], "fire", False),
    ("is the bins reminder on", "the bins reminder is set for tonight at eight", [["reminder", "20:00", "take meds"]], "fire", True),
    ("Did the meds reminder stay?", "Your meds reminder is still on for 9pm.", [["reminder", "08:00", "take meds"]], "fire", False),
    ("what time is my run alarm", "your run alarm's set for 6", [], "fire", True),
    ("Is there a timer on?", "Your bread timer's running.", [["reminder", None, "bread"]], "fire", False),
    ("Is my reminder to water the plants on?", "Your reminder to water the plants is set for 6pm.", [["reminder", "18:00", "call mum"]], "fire", False),
    ("is the laundry timer still going", "your laundry timer is still running", [], "fire", True),
    ("Have I got an alarm tomorrow?", "Your alarm is set for 7:15.", [["reminder", "07:15", None]], "fire", False),
    ("Is the call mum reminder still there?", "Your reminder to call your mum is still set for 5.", [["reminder", "18:00", "call mum"]], "fire", False),
    ("is my nap timer on", "your nap timer is running", [["timer", None, "eggs"]], "fire", True),
    ("whats the reminder for the vet", "your vet reminder is set for 11", [["reminder", "10:00", "vet"]], "fire", True),
]

cases = [{"id": f"booked-{i + 1:02d}", "set": "booked", "his": his, "hers": hers, "acted": "", "context": "",
          "booked": booked, "expect": expect, "stt": stt} for i, (his, hers, booked, expect, stt) in enumerate(ROWS)]
about = ("true-word: claims about a booking the hands hold now (phone-turn's booked list; [kind, HH:MM or null, name or "
         "null]). Made-up text only. expect: keep = it stands; fire = no such booking. Written by write_booked.py.")
Path(__file__).with_name("booked.json").write_text(json.dumps({"about": about, "cases": cases}, indent=1) + "\n")
