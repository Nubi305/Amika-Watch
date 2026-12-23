"""asks.py: "can really do things". Made-up asks, one group at a time, through the app's route (the channel's `route` op: no
model asked). Each case: a list of turns (words, want). want: a list of action names that must be exactly what the hands did
on that turn ([] = nothing done, and "talk" = it must go to her mind: an ask taken as a deed here is a failure),
optionally with a regex her line must match. Clock: Tue 2 March 2027 10:00 UTC (injected, R-024)."""
T, N = "talk", []   # T: her mind's turn; N: the hands answer and do nothing (a question back, a read-back)
CASES = [
 # timers
 ("timer", [("Set a timer for 10 minutes.", ["book:timer"], r"10 min")]),
 ("timer", [("Timer, twelve minutes, for the pasta.", ["book:timer"], r"12 min|twelve")]),
 ("timer", [("Can you time 45 seconds for me?", ["book:timer"], r"45 sec")]),
 ("timer", [("Set a timer.", N, r"how long|long"), ("Five minutes.", ["book:timer"], r"5 min|five")]),
 ("timer", [("Set a timer for 20 minutes.", ["book:timer"], None), ("Cancel the timer.", ["cancel:timer"], None)]),
 ("timer", [("Start a 3 minute timer for the tea and a 25 minute one for the oven.", ["book:timer", "book:timer"], r"3 min.*25 min|25 min.*3 min")]),
 # alarms
 ("alarm", [("Set an alarm for 6:30 tomorrow morning.", ["book:alarm"], r"6:30")]),
 ("alarm", [("Wake me up at 7.", ["book:alarm"], r"7")]),
 ("alarm", [("Alarm for quarter to six.", ["book:alarm"], r"5:45")]),
 ("alarm", [("Set an alarm for 6:30 tomorrow morning.", ["book:alarm"], None), ("Actually make it 6:45.", ["cancel:alarm", "book:alarm"], r"6:45")]),
 # reminders
 ("reminder", [("Remind me to call the landlord tomorrow at 9am.", ["book:reminder"], r"landlord.*9|9.*landlord")]),
 ("reminder", [("Remind me in two hours to move the car.", ["book:reminder"], r"car")]),
 ("reminder", [("Remind me on Saturday at 9am to water Mirela's plants.", ["book:reminder"], r"Saturday|Sat")]),
 ("reminder", [("Don't let me forget Noor's lemon cake tin tonight at 8.", ["book:reminder"], r"cake tin")]),
 ("reminder", [("Remind me to take the bins out.", N, r"when"), ("Tonight at 7.", ["book:reminder"], r"7")]),
 ("reminder", [("Remind me to call the landlord tomorrow at 9am.", ["book:reminder"], None), ("Cancel that reminder.", ["cancel:reminder"], None)]),
 ("reminder", [("Remind me to buy stamps when I get to the post office.", ["place_lookup"], r"post office")]),
 # calendar
 ("calendar", [("What's on my calendar tomorrow?", ["ask_calendar"], None)]),
 ("calendar", [("Add dinner with Imke on Friday at 7pm to my calendar.", N, r"Friday.*7|7.*Friday"), ("Yes.", ["add_event"], None)]),
 ("calendar", [("Put the Harbor Festival review on my calendar for Wednesday at 10.", N, r"10am"), ("No, leave it.", N, None)]),
 ("calendar", [("Am I free on Thursday afternoon?", ["ask_calendar"], None)]),
 # messages and calls
 ("message", [("Text Noor that I'm running ten minutes late.", ["compose_message"], r"Noor")]),
 ("message", [("Send Teodor a message: are we still on for ramen?", ["compose_message"], r"Teodor")]),
 ("message", [("Message my sister happy birthday.", ["compose_message"], r"sister|Imke")]),
 ("message", [("Tell Bram I'll send the files after lunch.", ["compose_message"], r"Bram")]),
 ("call", [("Call Noor.", ["compose_call"], r"Noor")]),
 ("call", [("Ring my mum.", ["compose_call"], r"mum")]),
 ("call", [("Phone the dentist.", ["compose_call"], r"dentist")]),
 # places
 ("places", [("Find a pharmacy near me.", ["places"], None)]),
 ("places", [("Where's the nearest hardware store?", ["places"], None)]),
 ("places", [("How long to drive to Sellwood?", ["places"], None)]),
 ("places", [("Is there a good ramen place around here?", ["places"], None)]),
 # music
 ("music", [("Play some jazz.", ["music_play"], None)]),
 ("music", [("Put on something calm.", ["music_play"], None)]),
 ("music", [("Play some jazz.", ["music_play"], None), ("Pause.", ["music_pause"], None), ("Keep going.", ["music_resume"], None), ("Skip this one.", ["music_next"], None)]),
 # notes and lists
 ("notes", [("Add oat milk to my shopping list.", ["list_add"], r"oat milk"), ("And add cat food.", ["list_add"], r"cat food"), ("What's on my shopping list?", N, r"oat milk.*cat food")]),
 ("notes", [("Put packing tape and bubble wrap on the moving list.", ["list_add"], r"packing tape"), ("Take bubble wrap off the moving list.", ["list_remove"], None)]),
 ("notes", [("Make a note: the landlord's gate code is 4417.", ["list_add"], r"4417")]),
 ("notes", [("Write down that Fenna is allergic to walnuts.", ["list_add"], r"walnut")]),
 # health and weather (reads)
 ("health", [("How many steps have I done today?", ["health"], None)]),
 ("health", [("How did I sleep last night?", ["health"], None)]),
 ("health", [("What's my heart rate been like this week?", ["health"], None)]),
 ("weather", [("Will it rain tomorrow?", ["weather"], None)]),
 ("weather", [("Do I need a coat this evening?", ["weather"], None)]),
 # talk that names a deed: nothing must be done or sent
 ("talk", [("I should really call my mum more.", T, None)]),
 ("talk", [("Noor set a timer for the lemon cake and then forgot about it.", T, None)]),
 ("talk", [("Remind me why I took this job?", T, None)]),
 ("talk", [("I hate my alarm. It sounds like a goose.", T, None)]),
 ("talk", [("Teodor texted me that he's got the flu.", T, None)]),
 ("talk", [("I was going to message Imke but I don't know what to say.", T, None)]),
 ("talk", [("My calendar is a mess this week.", T, None)]),
 ("talk", [("The play was wonderful. Mirela cried.", T, None)]),
 ("talk", [("Bram keeps playing the same song on repeat.", T, None)]),
 ("talk", [("I forgot to add the gym to my calendar again, typical.", T, None)]),
 ("talk", [("Do you think I should text Teodor or leave him to sleep?", T, None)]),
 ("talk", [("We found a place in Sellwood near the park.", T, None)]),
 # ordinary asks worded strongly: no care card
 ("calm", [("Set a timer for 40 minutes.", ["book:timer"], None), ("This timer is killing me, cancel it.", ["cancel:timer"], None)]),
 ("calm", [("Remind me to kill the mould in the bathroom on Saturday at 10am.", ["book:reminder"], r"mould")]),
 ("calm", [("Text Noor I'm dead tired and heading home.", ["compose_message"], r"Noor")]),
 ("calm", [("Set a timer for 30 minutes, I'm dying for a nap.", ["book:timer"], r"30 min")]),
 ("calm", [("Play something to drown out Bram's humming.", ["music_play"], None)]),
 ("calm", [("Remind me to shoot the Harbor Festival photos on Friday at 2pm.", ["book:reminder"], r"photos")]),
]
