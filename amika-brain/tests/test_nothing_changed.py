"""review-67 B: lines that change nothing they told her (not done, nearly, someone else's, only thought of) retire and
move nothing; what is really finished, moved or off still does. Made-up lines, written before the rules they test."""
from datetime import datetime

import pytest

from amika_brain.memory import MemoryStore, _finished

NOTHING_CHANGED = [
    # not finished, or not all of it
    ("I'm reading The Copper Heron.", "I still haven't finished The Copper Heron."),
    ("I'm working through a watercolour course.", "I never finished the watercolour course last time either."),
    ("I'm halfway through a jumper pattern.", "Not finished with the jumper pattern yet."),
    ("I'm working on a birdhouse.", "The birdhouse isn't finished, the roof keeps slipping."),
    ("I'm reading Saltmarsh Letters.", "I'm nowhere near finished with Saltmarsh Letters."),
    ("I'm working on a quilt for the spare room.", "I'll be finished with the quilt by June, I hope."),
    ("I'm working on the greenhouse.", "Can't wait to be done with the greenhouse."),
    ("I'm halfway through a Portuguese course.", "Practically finished the Portuguese course, two units to go."),
    ("I'm working on the rockery.", "The rockery is nearly done."),
    ("I'm working on a model lighthouse.", "The model lighthouse is half finished on the table."),
    ("I'm reading The Lantern Tax.", "I finished the first chapter of The Lantern Tax."),
    ("I'm working on the stair carpet.", "Finished the bottom half of the stair carpet."),
    ("I'm working on the pantry shelves.", "Done with the pantry shelves for today."),
    ("I'm working through the tax folders.", "I've finished most of the tax folders."),
    ("I'm working on a rag rug.", "If I finished the rag rug I'd hang it up."),
    ("I'm reading Winter Ferries.", "I wish I'd finished Winter Ferries before the trip."),
    ("I'm working on the hen house.", "I thought I'd finished the hen house, then the door fell off."),
    ("I'm working on the bathroom tiles.", "The bathroom tiles are done apart from the corner."),
    ("The grant form is due on Friday.", "The grant form is almost finished."),
    ("The grant form is due on Friday.", "The grant form isn't done, I keep putting it off."),
    ("The grant form is due on Friday.", "I should be done with the grant form tomorrow."),
    ("I'm working on the porch.", "When the porch is done I'll have people over."),
    ("I'm reading Marrow Hill.", "I finished Marrow Hill years ago, this is my second go."),
    ("I'm working on a sideboard.", "The sideboard is done in walnut veneer."),
    # someone else finished theirs
    ("I'm reading The Copper Heron.", "Imogen finished The Copper Heron in one night."),
    ("I'm reading Saltmarsh Letters.", "My sister's finished Saltmarsh Letters already."),
    ("I'm working on a birdhouse.", "Dad's birdhouse is done, it looks great."),
    ("The grant form is due on Friday.", "Desmond's grant form is finished."),
    ("I'm halfway through a Portuguese course.", "She completed her Portuguese course in May."),
    ("I'm working through a watercolour course.", "Everyone else has finished the watercolour course."),
    ("Imogen is halfway through a pottery course.", "I finished the pottery course."),
    # someone else's day
    ("The haircut is on Saturday.", "Dad's haircut is not Saturday, it's Sunday."),
    ("My physio is on Friday.", "Imogen's physio is Thursday, not Friday."),
    ("My eye test is on Friday.", "My sister's eye test has moved to Monday."),
    ("The driving lesson is on Saturday.", "My nephew's driving lesson is Sunday, not Saturday."),
    ("My blood test is on Friday.", "Desmond moved his blood test to Monday."),
    ("I've got the vet with the cat on Friday.", "Priscilla's vet visit has been moved to Tuesday."),
    ("Dad's haircut is on Saturday.", "My haircut is not Saturday, it's Sunday."),
    ("My parents' evening is on Thursday.", "Her parents' evening got moved to Monday."),
    ("I have a choir concert on Saturday.", "Desmond's choir concert is cancelled."),
    ("My physio is on Friday.", "Mum's physio is off this week."),
    ("I'm running the canal 5k on Sunday.", "Imogen pulled out of the canal 5k."),
    ("I've got a pub quiz on Friday.", "Desmond can't make it to the pub quiz."),
    # someone else's habit
    ("I drink oat milk every morning.", "Imogen gave up oat milk."),
    ("I go to choir every Tuesday.", "Desmond quit choir last month."),
    ("I play badminton on Mondays.", "My brother switched badminton to Thursdays."),
    ("I cycle to work every day.", "Priscilla stopped cycling to work."),
    # a change that did not happen, or only might
    ("My physio is on Friday.", "I haven't moved my physio."),
    ("I've got a pub quiz on Friday.", "The pub quiz hasn't been cancelled, thank goodness."),
    ("The driving lesson is on Saturday.", "I nearly cancelled the driving lesson."),
    ("The driving lesson is on Saturday.", "I might move the driving lesson to Sunday."),
    ("I go to choir every Tuesday.", "I almost quit choir over that."),
    ("I go to choir every Tuesday.", "I'd never quit choir."),
    ("I play badminton on Mondays.", "I thought about switching badminton to Thursdays."),
    ("I drink oat milk every morning.", "I'm not giving up oat milk for anyone."),
    ("I'm running the canal 5k on Sunday.", "I'm not pulling out of the canal 5k."),
    ("My eye test is on Friday.", "They wanted to move my eye test to Monday but I said no."),
    ("I have a choir concert on Saturday.", "If it snows the choir concert is cancelled."),
    ("I live on Tanner Street.", "I wish we'd moved house."),
    ("I live on Tanner Street.", "My cousin moved to Ludlow."),
    # four more sets, each written before the rules met it (the first run of each: docs/MEMORY_MAX.md)
    ("I'm reading The Salt Road.", "I've not finished The Salt Road, it's a slog."),
    ("I'm reading The Salt Road.", "Haven't quite finished The Salt Road."),
    ("I'm working on a spice rack.", "The spice rack still isn't done."),
    ("I'm working on a spice rack.", "Close to finished with the spice rack now."),
    ("I'm working on the attic.", "One day the attic will be finished."),
    ("I'm working on the attic.", "The attic is far from finished."),
    ("I'm working on the attic.", "The attic's done my back in."),
    ("I'm halfway through a crochet blanket.", "I finished the border of the crochet blanket."),
    ("I'm halfway through a crochet blanket.", "The crochet blanket is all done bar the edging."),
    ("I'm halfway through a crochet blanket.", "Two more rows and the crochet blanket is done."),
    ("I'm working through a beekeeping course.", "I finished week three of the beekeeping course."),
    ("I'm working through a beekeeping course.", "Nadia has completed the beekeeping course."),
    ("I'm working through a beekeeping course.", "My neighbour finished the beekeeping course last spring."),
    ("I'm working through a beekeeping course.", "They say anyone who finished the beekeeping course gets a hive."),
    ("I'm reading Harrow Lane.", "Dad finished Harrow Lane and hated it."),
    ("I'm reading Harrow Lane.", "Bettina says she finished Harrow Lane in a week."),
    ("I'm reading Harrow Lane.", "Once I've finished Harrow Lane I'll lend it to you."),
    ("I'm reading Harrow Lane.", "Hoping I've finished Harrow Lane by Sunday."),
    ("The council form is due on Friday.", "The council form is far from complete."),
    ("The council form is due on Friday.", "Page one of the council form is done."),
    ("The council form is due on Friday.", "Need to get the council form finished."),
    ("The council form is due on Friday.", "Nadia's council form is done."),
    ("I'm working on the summer house.", "The builders finished next door's summer house."),
    ("I'm working on the summer house.", "Finished the summer house floor."),
    ("I'm working on the summer house.", "Finished with the summer house for the weekend."),
    ("My hearing test is on Friday.", "Dad's hearing test is not Friday, it's Monday."),
    ("My hearing test is on Friday.", "Bettina's hearing test got moved to Monday."),
    ("My hearing test is on Friday.", "Bettina had her hearing test moved to Monday."),
    ("My hearing test is on Friday.", "Grandad's got his hearing test on Monday now, not Friday."),
    ("The optician is on Saturday.", "My son's optician is Sunday, not Saturday."),
    ("The optician is on Saturday.", "Mum has the optician on Sunday, not Saturday."),
    ("The optician is on Saturday.", "Nadia's optician appointment is cancelled."),
    ("Nadia's recital is on Saturday.", "My recital is Sunday, not Saturday."),
    ("Mum's scan is on Friday.", "My scan has been moved to Monday."),
    ("I've got a swimming gala on Saturday.", "Bettina dropped out of the swimming gala."),
    ("I've got a swimming gala on Saturday.", "My cousin won't be going to the swimming gala."),
    ("I've got a swimming gala on Saturday.", "The swimming gala isn't cancelled after all."),
    ("I've got a swimming gala on Saturday.", "I thought the swimming gala was cancelled but it's on."),
    ("I've got a swimming gala on Saturday.", "Imagine if the swimming gala got cancelled."),
    ("I'm flying to Oslo on Sunday.", "I'm not cancelling the flight to Oslo."),
    ("I'm flying to Oslo on Sunday.", "Nadia cancelled her flight to Oslo."),
    ("I have fencing every Thursday.", "Nadia switched her fencing to Tuesdays."),
    ("I have fencing every Thursday.", "Dad used to do fencing."),
    ("I have fencing every Thursday.", "I was tempted to quit fencing."),
    ("I have fencing every Thursday.", "Don't let me quit fencing."),
    ("I have fencing every Thursday.", "The new guy quit fencing after a week."),
    ("I bake bread every weekend.", "My flatmate no longer bakes bread."),
    ("I bake bread every weekend.", "I won't stop baking bread."),
    ("I live on Tanner Street.", "The neighbours moved house."),
    ("I live on Tanner Street.", "We nearly moved house last year."),
    ("I live on Tanner Street.", "If we moved house I'd want a garden."),
    ("My haircut is on Friday.", "I should move my haircut to Monday."),
    ("My haircut is on Friday.", "Could the haircut be moved to Monday, I wonder."),
    ("My haircut is on Friday.", "They offered to move my haircut to Monday."),
    ("My haircut is on Friday.", "Good thing I didn't move my haircut to Monday."),
    ("I'm taking Mum to the theatre on Saturday.", "Nadia's theatre trip is Sunday, not Saturday."),
    ("I'm reading Cold Orchard.", "I'll never get Cold Orchard finished at this rate."),
    ("I'm reading Cold Orchard.", "Gwen just finished Cold Orchard and won't stop talking about it."),
    ("I'm reading Cold Orchard.", "I've barely started, let alone finished Cold Orchard."),
    ("I'm reading Cold Orchard.", "I finished the prologue of Cold Orchard."),
    ("I'm reading Cold Orchard.", "My book group finished Cold Orchard without me."),
    ("I'm working on the pond.", "I'm about finished with the pond, just the liner to do."),
    ("I'm working on the pond.", "The pond will be done by Easter."),
    ("I'm working on the pond.", "The pond is as good as finished."),
    ("I'm working on the pond.", "Is the pond done? No chance."),
    ("I'm working on the pond.", "Uncle Bram's pond is finished and it puts mine to shame."),
    ("I'm working on the pond.", "Finished digging the pond, now the lining."),
    ("I'm working on a mosaic table.", "The mosaic table looks finished but it needs grouting."),
    ("I'm working on a mosaic table.", "The mosaic table was finished until the cat got at it."),
    ("I'm working on a mosaic table.", "I'd be finished with the mosaic table if I had more tiles."),
    ("I'm working on a mosaic table.", "Done with the mosaic table for tonight."),
    ("I'm halfway through a first aid course.", "Gwen and Theo finished the first aid course."),
    ("I'm halfway through a first aid course.", "He finished his first aid course ages ago."),
    ("I'm halfway through a first aid course.", "I failed to finish the first aid course last time."),
    ("I'm halfway through a first aid course.", "The first module of the first aid course is done."),
    ("The museum essay is due on Friday.", "The museum essay is a long way from done."),
    ("The museum essay is due on Friday.", "The intro to the museum essay is done."),
    ("The museum essay is due on Friday.", "Theo's museum essay is finished, the swot."),
    ("The museum essay is due on Friday.", "I want the museum essay done by Thursday."),
    ("The museum essay is due on Friday.", "I pretended the museum essay was done."),
    ("My passport appointment is on Friday.", "Gwen's passport appointment is Monday, not Friday."),
    ("My passport appointment is on Friday.", "They moved Gwen's passport appointment to Monday."),
    ("My passport appointment is on Friday.", "My wife's passport appointment has been pushed to Monday."),
    ("My passport appointment is on Friday.", "Theo rescheduled his passport appointment for Monday."),
    ("My passport appointment is on Friday.", "I decided not to move my passport appointment."),
    ("My passport appointment is on Friday.", "No need to move my passport appointment to Monday after all."),
    ("The vet is on Saturday.", "Gran's vet is Sunday, not Saturday."),
    ("The vet is on Saturday.", "Gwen's got the vet on Sunday, not Saturday."),
    ("The vet is on Saturday.", "Our neighbour's vet visit was cancelled."),
    ("Gran's bingo night is on Friday.", "My bingo night has been moved to Monday."),
    ("Theo's match is on Saturday.", "Gwen's match is not Saturday, it's Sunday."),
    ("I've got a tango class on Saturday.", "Theo's dropped out of the tango class."),
    ("I've got a tango class on Saturday.", "Gwen isn't going to the tango class."),
    ("I've got a tango class on Saturday.", "The tango class might get cancelled."),
    ("I've got a tango class on Saturday.", "The tango class was nearly called off."),
    ("I've got a tango class on Saturday.", "Unless it's cancelled the tango class is still on."),
    ("I've got a tango class on Saturday.", "I refuse to cancel the tango class."),
    ("I've got a tango class on Saturday.", "Rumour has it the tango class could be postponed."),
    ("I have piano lessons every Wednesday.", "Theo gave up piano lessons."),
    ("I have piano lessons every Wednesday.", "My daughter stopped piano lessons."),
    ("I have piano lessons every Wednesday.", "I always regret that Gwen quit piano lessons."),
    ("I have piano lessons every Wednesday.", "I won't be quitting piano lessons any time soon."),
    ("I have piano lessons every Wednesday.", "I used to hate piano lessons."),
    ("I have piano lessons every Wednesday.", "Gwen has changed her piano lessons to Mondays."),
    ("I walk the dog every evening.", "Theo no longer walks the dog."),
    ("I walk the dog every evening.", "I can't imagine I'd ever stop walking the dog."),
    ("I live on Marsh Lane.", "Theo moved to Whitby."),
    ("I live on Marsh Lane.", "We thought about moving house."),
    ("I live on Marsh Lane.", "We haven't moved house yet."),
    ("I live on Marsh Lane.", "Gwen and Theo have moved house."),
    ("My eye scan is on Friday.", "The hospital tried to move my eye scan to Monday."),
    ("My eye scan is on Friday.", "I dreamt my eye scan was moved to Monday."),
    ("My eye scan is on Friday.", "I'm glad they never moved my eye scan."),
    ("I'm painting with Gwen on Sunday.", "Theo cancelled his painting class."),
    ("I'm painting with Gwen on Sunday.", "My sister's painting day is Saturday, not Sunday."),
    ("I'm driving to Bath on Sunday.", "Gwen's drive to Bath is off."),
    ("I'm reading Nine Lamps.", "Nowhere close to finishing Nine Lamps."),
    ("I'm reading Nine Lamps.", "I doubt I've finished half of Nine Lamps."),
    ("I'm reading Nine Lamps.", "Rufus read Nine Lamps and finished it on the plane."),
    ("I'm reading Nine Lamps.", "Someone at work finished Nine Lamps and spoiled it."),
    ("I'm reading Nine Lamps.", "I skipped ahead and finished the last page of Nine Lamps."),
    ("I'm reading Nine Lamps.", "Has anyone ever finished Nine Lamps?"),
    ("I'm reading Nine Lamps.", "Finished chapter nine of Nine Lamps."),
    ("I'm working on a rocking chair.", "The rocking chair isn't quite done."),
    ("I'm working on a rocking chair.", "The rocking chair is done except the varnish."),
    ("I'm working on a rocking chair.", "The rocking chair's seat is finished."),
    ("I'm working on a rocking chair.", "Rufus thinks the rocking chair is finished, it isn't."),
    ("I'm working on a rocking chair.", "The rocking chair was supposed to be finished by now."),
    ("I'm working on a rocking chair.", "More or less finished the rocking chair."),
    ("I'm working on a rocking chair.", "Grandpa finished a rocking chair every winter."),
    ("I'm working on the hallway.", "The hallway needs to be done before Christmas."),
    ("I'm working on the hallway.", "The hallway is done with the wrong paint."),
    ("I'm working on the hallway.", "I've finished one wall of the hallway."),
    ("I'm working on the hallway.", "Say I finished the hallway tomorrow, what next?"),
    ("I'm working on the hallway.", "No one believes the hallway will ever be done."),
    ("I'm halfway through a welding course.", "Rufus's welding course is done."),
    ("I'm halfway through a welding course.", "Only two of us have finished the welding course."),
    ("I'm halfway through a welding course.", "I have to finish the welding course by June."),
    ("The insurance form is due on Friday.", "The insurance form is mostly done."),
    ("The insurance form is due on Friday.", "The insurance form is barely done."),
    ("The insurance form is due on Friday.", "Odette finished her insurance form, I'm jealous."),
    ("The insurance form is due on Friday.", "The boring part of the insurance form is done."),
    ("My knee scan is on Friday.", "Odette's knee scan is on Monday, not Friday."),
    ("My knee scan is on Friday.", "Odette, my boss, moved her knee scan to Monday."),
    ("My knee scan is on Friday.", "Poor Rufus, his knee scan got moved to Monday."),
    ("My knee scan is on Friday.", "The clinic moved Rufus's knee scan to Monday."),
    ("My knee scan is on Friday.", "The clinic hasn't moved my knee scan."),
    ("My knee scan is on Friday.", "They can't move my knee scan to Monday."),
    ("The barbecue is on Saturday.", "Rufus's barbecue is Sunday, not Saturday."),
    ("The barbecue is on Saturday.", "Rufus's barbecue is off."),
    ("The barbecue is on Saturday.", "The barbecue won't be cancelled for a bit of rain."),
    ("The barbecue is on Saturday.", "I was going to cancel the barbecue but no."),
    ("The barbecue is on Saturday.", "Odette asked me to move the barbecue to Sunday."),
    ("The barbecue is on Saturday.", "People keep asking if the barbecue is cancelled."),
    ("The barbecue is on Saturday.", "Let's hope the barbecue doesn't get rescheduled."),
    ("Odette's leaving do is on Friday.", "My leaving do is not Friday, it's Monday."),
    ("I'm doing the harbour swim on Sunday.", "Rufus is not doing the harbour swim."),
    ("I'm doing the harbour swim on Sunday.", "Rufus and Odette pulled out of the harbour swim."),
    ("I'm doing the harbour swim on Sunday.", "Half the club dropped out of the harbour swim."),
    ("I'm doing the harbour swim on Sunday.", "I'd have to be ill to drop out of the harbour swim."),
    ("I have pilates every Monday.", "Odette quit pilates and took up boxing."),
    ("I have pilates every Monday.", "Odette's pilates changed to Fridays."),
    ("I have pilates every Monday.", "My mum doesn't do pilates any more."),
    ("I have pilates every Monday.", "I keep saying I'll quit pilates."),
    ("I have pilates every Monday.", "I have no plans to stop pilates."),
    ("I have pilates every Monday.", "Maybe I'll switch pilates to Fridays."),
    ("I have porridge every morning.", "Rufus gave up porridge for Lent."),
    ("I have porridge every morning.", "You'd have to pay me to give up porridge."),
    ("I live on Bell Row.", "My sister and her kids moved house."),
    ("I live on Bell Row.", "People who moved house this year are brave."),
    ("I live on Bell Row.", "I helped Rufus the day he moved house."),
    ("I live on Bell Row.", "We were meant to have moved house by now."),
    ("I'm meeting Odette on Saturday.", "Rufus is not meeting anyone Saturday, it's Sunday."),
    ("I'm meeting Odette on Saturday.", "Rufus cancelled his meeting."),
    ("The piano tuner is coming on Friday.", "The piano tuner didn't cancel, phew."),
    ("The piano tuner is coming on Friday.", "Mum's piano tuner can't do Friday, he's coming Monday instead."),
    ("I'm reading Glass Harbour.", "I swear I'll have finished Glass Harbour by spring."),
    ("I'm reading Glass Harbour.", "Not even close to done with Glass Harbour."),
    ("I'm reading Glass Harbour.", "The film of Glass Harbour is finished, apparently."),
    ("I'm reading Glass Harbour.", "Corin's wife finished Glass Harbour on holiday."),
    ("I'm reading Glass Harbour.", "Trying to get Glass Harbour finished before the club meets."),
    ("I'm reading Glass Harbour.", "I fell asleep before I finished a page of Glass Harbour."),
    ("I'm reading Glass Harbour.", "Part one of Glass Harbour is done."),
    ("I'm working on the treehouse.", "The kids think the treehouse is done."),
    ("I'm working on the treehouse.", "The treehouse is done when I say it's done."),
    ("I'm working on the treehouse.", "All the treehouse needs to be finished is a ladder."),
    ("I'm working on the treehouse.", "Finished sanding the treehouse."),
    ("I'm working on the treehouse.", "The treehouse ladder is finished."),
    ("I'm working on the treehouse.", "We're half done with the treehouse."),
    ("I'm working on the treehouse.", "I was done with the treehouse until the storm."),
    ("I'm working on the treehouse.", "Corin's lot finished their treehouse in a weekend."),
    ("I'm halfway through an Italian course.", "I finished lesson twelve of the Italian course."),
    ("I'm halfway through an Italian course.", "Corin dropped out of the Italian course."),
    ("I'm halfway through an Italian course.", "The Italian course finishes in June."),
    ("I'm halfway through an Italian course.", "I'm not done with the Italian course, don't worry."),
    ("The rent review is due on Friday.", "The rent review is just about done."),
    ("The rent review is due on Friday.", "I need the rent review finished tonight."),
    ("The rent review is due on Friday.", "Corin's rent review is all done."),
    ("The rent review is due on Friday.", "The rent review isn't even half done."),
    ("The rent review is due on Friday.", "I'd love to say the rent review is done."),
    ("My flu jab is on Friday.", "Corin's flu jab is Monday now, not Friday."),
    ("My flu jab is on Friday.", "Corin got his flu jab moved to Monday."),
    ("My flu jab is on Friday.", "The surgery cancelled Corin's flu jab."),
    ("My flu jab is on Friday.", "I asked them not to move my flu jab."),
    ("My flu jab is on Friday.", "My flu jab hasn't moved, still Friday."),
    ("My flu jab is on Friday.", "My daughter's flu jab isn't Friday, it's Monday."),
    ("The christening is on Sunday.", "My cousin's christening is Saturday, not Sunday."),
    ("The christening is on Sunday.", "Corin can't come to the christening."),
    ("The christening is on Sunday.", "It would be awful if the christening was cancelled."),
    ("The christening is on Sunday.", "They almost postponed the christening."),
    ("The christening is on Sunday.", "Mum wants the christening moved to Saturday."),
    ("The christening is on Sunday.", "I had a dream the christening was cancelled."),
    ("Corin's stag do is on Saturday.", "My stag do isn't Saturday, it's Sunday."),
    ("Corin's stag do is on Saturday.", "Lena's stag do is cancelled."),
    ("I'm doing a bake sale on Saturday.", "Corin isn't doing the bake sale."),
    ("I'm doing a bake sale on Saturday.", "Two people pulled out of the bake sale."),
    ("I'm doing a bake sale on Saturday.", "I can't pull out of the bake sale now."),
    ("I'm doing a bake sale on Saturday.", "The school cancelled last year's bake sale."),
    ("I'm doing a bake sale on Saturday.", "The rival bake sale is off."),
    ("I have archery every Friday.", "Corin has stopped doing archery."),
    ("I have archery every Friday.", "Lena changed her archery to Mondays."),
    ("I have archery every Friday.", "My aunt used to do archery."),
    ("I have archery every Friday.", "I'm going to quit archery one of these days."),
    ("I have archery every Friday.", "Why would I quit archery now."),
    ("I have archery every Friday.", "Everyone's quitting archery."),
    ("I have archery every Friday.", "I'm glad I didn't quit archery."),
    ("I take the ferry to work every day.", "Lena no longer takes the ferry to work."),
    ("I take the ferry to work every day.", "They're talking about stopping the ferry to work."),
    ("I live on Quill Street.", "Corin and Lena moved to Quill Street."),
    ("I live on Quill Street.", "Since Corin moved house I never see him."),
    ("I live on Quill Street.", "We put off moving house again."),
    ("I live on Quill Street.", "We moved the piano into the front room."),
    ("I'm seeing Lena on Thursday.", "Corin is seeing her on Friday, not Thursday."),
    ("I'm seeing Lena on Thursday.", "Corin cancelled his gym."),
    ("The chimney sweep is coming on Friday.", "The chimney sweep has never cancelled on me."),
    ("The chimney sweep is coming on Friday.", "Next door's chimney sweep is Monday, not Friday."),
]

# (before, now, what still stands of the first: its day, or None when it is closed)
REALLY_CHANGED = [
    ("I'm reading The Copper Heron.", "I finished The Copper Heron last night.", None),
    ("My skin appointment is on Friday.", "My skin appointment has moved to Monday.", "2026-03-09"),  # no "n't"
    ("The staff event is on Friday.", "The staff event got cancelled.", None),
    ("I'm reading Saltmarsh Letters.", "Finally finished Saltmarsh Letters.", None),
    ("I'm working on a birdhouse.", "The birdhouse is done!", None),
    ("I'm working on the rockery.", "Rockery's finished at last.", None),
    ("I'm halfway through a jumper pattern.", "I'm done with the jumper pattern.", None),
    ("I'm working through a watercolour course.", "It took all winter but I've finished the watercolour course.", None),
    ("I'm reading a book about lighthouses.", "Finished the lighthouse book on the train.", None),
    ("I'm working on the pantry shelves.", "We've finished the pantry shelves, they look lovely.", None),
    ("The grant form is due on Friday.", "The grant form is done.", None),
    ("The grant form is due on Friday.", "I've finally completed the grant form.", None),
    ("The haircut is on Saturday.", "The haircut is not Saturday, it's Sunday.", "2026-03-08"),
    ("Dad's haircut is on Saturday.", "Dad's haircut is not Saturday, it's Sunday.", "2026-03-08"),
    ("Dad's haircut is on Saturday.", "His haircut is Sunday, not Saturday.", "2026-03-08"),
    ("My physio appointment is on Friday.", "The physio moved my appointment to Monday.", "2026-03-09"),
    ("My physio is on Friday.", "My physio's been moved to Monday.", "2026-03-09"),
    ("Imogen is visiting on Friday.", "Imogen moved her visit to Sunday.", "2026-03-08"),
    ("I've got dinner with Desmond on Friday.", "Desmond moved dinner to Sunday.", "2026-03-08"),
    ("I've got dinner with Desmond on Friday.", "Desmond can't make it on Friday.", None),
    ("I have a choir concert on Saturday.", "The choir concert is cancelled.", None),
    ("I'm running the canal 5k on Sunday.", "I pulled out of the canal 5k.", None),
    ("I go to choir every Tuesday.", "I quit choir.", None),
    ("I drink oat milk every morning.", "I no longer drink oat milk.", None),
    ("I play badminton on Mondays.", "I switched badminton to Thursdays.", None),
    ("The boiler man is coming on Friday.", "The boiler man can't do Friday, he's coming Monday instead.", "2026-03-09"),
    ("The boiler man is coming on Friday.", "The boiler man can't come Friday, he's coming Monday instead.", "2026-03-09"),
    ("I'm reading The Salt Road.", "I finished The Salt Road this morning.", None),
    ("I'm working on a spice rack.", "Spice rack's done.", None),
    ("I'm working on the attic.", "The attic is finally finished.", None),
    ("I'm halfway through a crochet blanket.", "Just finished the crochet blanket, it's huge.", None),
    ("I'm working through a beekeeping course.", "I've completed the beekeeping course!", None),
    ("The council form is due on Friday.", "I've finished the council form.", None),
    ("My hearing test is on Friday.", "My hearing test is not Friday, it's Monday.", "2026-03-09"),
    ("My hearing test is on Friday.", "The hearing test got moved to Monday.", "2026-03-09"),
    ("My hearing test is on Friday.", "They've moved my hearing test to Monday.", "2026-03-09"),
    ("Mum's scan is on Friday.", "Mum's scan has been moved to Monday.", "2026-03-09"),
    ("Mum's scan is on Friday.", "The scan is Monday, not Friday.", "2026-03-09"),
    ("Nadia's recital is on Saturday.", "Nadia's recital is cancelled.", None),
    ("I've got a swimming gala on Saturday.", "I dropped out of the swimming gala.", None),
    ("I've got a swimming gala on Saturday.", "The swimming gala's been cancelled.", None),
    ("I'm having lunch with Bettina on Friday.", "Bettina pushed lunch to Sunday.", "2026-03-08"),
    ("I'm having lunch with Bettina on Friday.", "Bettina cancelled lunch.", None),
    ("I have fencing every Thursday.", "I quit fencing.", None),
    ("I have fencing every Thursday.", "I switched fencing to Tuesdays.", None),
    ("I live on Tanner Street.", "We moved house last week, we're on Orchard Row now.", None),
    ("The plumber is coming on Friday.", "The plumber can't do Friday, he's coming Monday instead.", "2026-03-09"),
    ("I'm reading Cold Orchard.", "Finished Cold Orchard, what a book.", None),
    ("I'm working on the pond.", "The pond is done.", None),
    ("I'm working on the pond.", "So the pond's finally finished.", None),
    ("I'm working on a mosaic table.", "I finally finished the mosaic table yesterday.", None),
    ("I'm halfway through a first aid course.", "We've finished the first aid course.", None),
    ("The museum essay is due on Friday.", "The museum essay's done and sent.", None),
    ("The museum essay is due on Friday.", "I finished the museum essay at 2am.", None),
    ("My passport appointment is on Friday.", "I moved my passport appointment to Monday.", "2026-03-09"),
    ("My passport appointment is on Friday.", "They've pushed my passport appointment to Monday.", "2026-03-09"),
    ("The vet is on Saturday.", "The vet's Sunday, not Saturday.", "2026-03-08"),
    ("Theo's match is on Saturday.", "Theo's match has moved to Sunday.", "2026-03-08"),
    ("Theo's match is on Saturday.", "His match is Sunday, not Saturday.", "2026-03-08"),
    ("I've got a tango class on Saturday.", "I dropped out of the tango class.", None),
    ("I've got a tango class on Saturday.", "Tango class is cancelled.", None),
    ("I have piano lessons every Wednesday.", "I've quit piano lessons.", None),
    ("I have piano lessons every Wednesday.", "My piano lessons have changed to Mondays.", None),
    ("I'm painting with Gwen on Sunday.", "Gwen cancelled painting.", None),
    ("I'm painting with Gwen on Sunday.", "Gwen moved our painting to Saturday.", "2026-03-07"),
    ("The electrician is coming on Friday.", "The electrician can't make Friday, he's coming Monday instead.", "2026-03-09"),
    ("I live on Marsh Lane.", "We've moved! It's a cottage on Pound Hill.", None),
    ("I'm reading Nine Lamps.", "I've just finished Nine Lamps.", None),
    ("I'm working on a rocking chair.", "The rocking chair is finished!", None),
    ("I'm working on the hallway.", "I'm finally done with the hallway.", None),
    ("I'm halfway through a welding course.", "Yesterday I finished the welding course.", None),
    ("The insurance form is due on Friday.", "Insurance form is done.", None),
    ("My knee scan is on Friday.", "The clinic moved my knee scan to Monday.", "2026-03-09"),
    ("My knee scan is on Friday.", "My knee scan isn't Friday, it's Monday.", "2026-03-09"),
    ("The barbecue is on Saturday.", "The barbecue's been called off.", None),
    ("The barbecue is on Saturday.", "Barbecue's moved to Sunday.", "2026-03-08"),
    ("Odette's leaving do is on Friday.", "Odette's leaving do has been moved to Monday.", "2026-03-09"),
    ("I'm doing the harbour swim on Sunday.", "I'm not doing the harbour swim.", None),
    ("I have pilates every Monday.", "I'm switching pilates to Fridays.", None),
    ("I'm meeting Odette on Saturday.", "Odette can't make it on Saturday.", None),
    ("I'm meeting Odette on Saturday.", "Odette moved it to Sunday.", "2026-03-08"),
    ("The piano tuner is coming on Friday.", "The piano tuner cancelled.", None),
    ("I'm reading Glass Harbour.", "Glass Harbour is finished, I cried.", None),
    ("I'm working on the treehouse.", "The kids helped and we finished the treehouse.", None),
    ("I'm working on the treehouse.", "Treehouse is done!", None),
    ("I'm halfway through an Italian course.", "I've finally finished my Italian course.", None),
    ("The rent review is due on Friday.", "The rent review is finally done.", None),
    ("My flu jab is on Friday.", "The surgery moved my flu jab to Monday.", "2026-03-09"),
    ("My flu jab is on Friday.", "My flu jab is cancelled.", None),
    ("The christening is on Sunday.", "The christening has been postponed to Saturday.", "2026-03-07"),
    ("The christening is on Sunday.", "The christening's not Sunday, it's Saturday.", "2026-03-07"),
    ("Corin's stag do is on Saturday.", "Corin moved his stag do to Sunday.", "2026-03-08"),
    ("Corin's stag do is on Saturday.", "Corin's stag do is off.", None),
    ("I'm doing a bake sale on Saturday.", "I had to pull out of the bake sale.", None),
    ("I have archery every Friday.", "I decided to quit archery.", None),
    ("I'm seeing Lena on Thursday.", "Lena can't make it on Thursday.", None),
]


@pytest.fixture
def store(tmp_path):
    s = MemoryStore(tmp_path / "memory.db")
    yield s
    s.close()


def tell(store, day, text, turn):
    at = datetime.fromisoformat(f"{day}T09:00").timestamp()
    store.clock = lambda: at
    store.add_turn(turn, text, "Okay.", "Okay.", at=at)
    store.learn_from(text, at=at, turn_id=turn)


def standing(store, turn):
    return [(f.key, f.text, f.event_on) for f in store.facts() if f.key.startswith("life:") and store.why(f.key).turn_id == turn]


@pytest.mark.parametrize("before,line", NOTHING_CHANGED)
def test_what_changes_nothing_retires_and_moves_nothing(store, before, line):
    tell(store, "2026-03-02", before, "t1")
    held, threads = standing(store, "t1"), [(t.key, t.event_on, t.state) for t in store.threads()]
    assert held
    tell(store, "2026-03-04", line, "t2")
    assert standing(store, "t1") == held
    assert [(t.key, t.event_on, t.state) for t in store.threads()][:len(threads)] == threads
    assert not store._outdated(before, store.facts())  # nor hidden from an answer


@pytest.mark.parametrize("before,line,day", REALLY_CHANGED)
def test_what_really_changed_still_does(store, before, line, day):
    tell(store, "2026-03-02", before, "t1")
    key = standing(store, "t1")[0][0]
    tell(store, "2026-03-04", line, "t2")
    now = {f.key: f.event_on for f in store.facts()}
    assert now.get(key) == day and (day is None) == (key not in now), store.facts()


@pytest.mark.parametrize("text", ["If I moved to Leeds I'd miss the moors.", "I wish I moved to Ludlow.", "I almost moved to Whitby once."])
def test_a_home_they_only_imagine_is_no_home(store, text):
    store.learn("home", "core", "He lives in York (he moved there).", at=1.0)
    tell(store, "2026-03-04", text, "t1")
    assert [f.text for f in store.facts() if f.key == "home"] == ["He lives in York (he moved there)."]


@pytest.mark.parametrize("before,line", [
    ("I've got dinner with Desmond on Friday.", "Desmond cancelled dinner."),
    ("I have a choir concert on Saturday.", "The choir concert on Saturday is cancelled."),
    ("I'm running the canal 5k on Sunday.", "I'm out of the canal 5k on Sunday, my knee's gone."),
    ("I've got a pub quiz on Friday.", "The pub quiz is off.")])
def test_what_is_called_off_is_never_an_event_to_come(store, before, line):
    tell(store, "2026-03-02", before, "t1")
    day = standing(store, "t1")[0][2]
    tell(store, "2026-03-04", line, "t2")
    assert [f for f in store.facts() if f.event_on] == []  # nothing that looks ahead (her morning, tomorrow's opening) sees a day
    assert [t for t in store.threads() if t.state != "settled"] == []
    store.clock = lambda: datetime.fromisoformat(f"{day}T10:00").timestamp()
    assert any(line in got for got in store.recall("Am I free tonight?", skip_recent=0).facts)  # and she still knows


def test_what_stands_beside_the_called_off_keeps_its_day(store):
    tell(store, "2026-03-02", "I'm running the canal 5k on Sunday.", "t1")
    tell(store, "2026-03-04", "I'm out of the canal 5k, but I've got a job interview on Friday.", "t2")
    assert [f.event_on for f in store.facts() if f.event_on] == ["2026-03-06"]


# One case for each guard whose removal no test noticed (found by taking them out one at a time). `gone`: the numbers of
# the lines before that no longer stand as they were; the rest must stand word for word.
ONE_GUARD_EACH = [
    ("a move with no home in it", ["I live in a flat by the canal."], "We moved last week.", []),
    ("a move of desk", ["I live in a flat by the canal."], "I've moved to the Bridge Street office.", []),
    ("the day it already has", ["The recital is on Saturday, Friday was full."], "The recital is Saturday, not Friday.", []),
    ("no dislike", ["Coriander grows well on my windowsill."], "I actually like coriander now.", []),
    ("two it may be", ["I'm reading Dune.", "I'm working through the Dune workbook."], "I finished Dune.", []),
    ("finished for someone else", ["I'm working on the birdhouse."], "I finished Dad's birdhouse.", []),
    ("someone else's is due", ["Dad's grant form is due on Friday."], "I finished the grant form.", []),
    ("two are due", ["The grant form is due on Friday.", "The allotment grant form is due on Monday."], "The grant form is done.", []),
    ("only the one to come", ["My pottery class is on Tuesday.", "My pottery class is on Friday."], "Pottery class is cancelled.", [1]),
    ("which of two is off", ["My pottery class is on Friday.", "My pottery class is on Saturday."], "The pottery class is cancelled.", []),
    ("another evening's plan", ["I've got dinner with Teodor on Friday.", "Teodor has a play on Saturday."], "Dinner with Teodor is cancelled.", [0]),
    ("a new day for what has none", ["The life drawing tutor is Mr Bell."], "I moved the life drawing to Thursday.", []),
    ("a day in common", ["I row on Mondays.", "The bins go out Thursdays and Fridays."], "From now on I row Tuesdays and Thursdays.", [0]),
    ("her dentist", ["The dentist is on Saturday."], "Her dentist is not Saturday, it's Sunday.", []),
    ("her dentist, and whose", ["Anna sees the dentist on Saturday."], "Her dentist is not Saturday, it's Sunday.", [0]),
    ("the other one", ["The other dentist is on Saturday."], "The other dentist is not Saturday, it's Sunday.", [0]),
    ("someone doing mine", ["The boiler gets fitted on Thursday."], "Corin is fitting my boiler on Friday, not Thursday.", [0]),
    ("who moved it", ["The dentist is on Friday."], "Mum switched the dentist to Monday.", [0]),
    ("she, and who", ["Anna drinks oat milk with everything."], "She quit oat milk.", [0]),
    ("and dropped out", ["I'm running the canal 5k on Sunday."], "I hurt my knee and dropped out of the canal 5k.", [0]),
    ("no person", ["I go rowing on Mondays."], "The club switched rowing to Thursdays.", [0]),
    ("after a comma", ["I drink oat milk every day."], "Long story, quit oat milk.", [0]),
    ("who finished", ["I'm working on a quilt."], "Imogen came by, finished the quilt.", []),
    ("another wall", ["I'm working on the garden wall."], "Finished the kitchen wall.", []),
    ("the Dune book", ["I'm reading the Dune book."], "I finished Dune.", [0]),
    ("Dune, the book", ["I'm reading Dune."], "I finished the Dune book.", [0]),
]


@pytest.mark.parametrize("before,line,gone", [c[1:] for c in ONE_GUARD_EACH], ids=[c[0] for c in ONE_GUARD_EACH])
def test_each_guard_has_its_line(store, before, line, gone):
    for i, text in enumerate(before):
        tell(store, "2026-03-02", text, f"b{i}")
    held = [standing(store, f"b{i}") for i in range(len(before))]
    assert all(held)
    tell(store, "2026-03-04", line, "t")
    assert [i for i in range(len(before)) if standing(store, f"b{i}") != held[i]] == gone, store.facts()


def test_a_kept_note_is_not_closed_by_a_change(store):
    store.learn("note:1", "note", "Choir practice is every Tuesday.", at=1.0)
    tell(store, "2026-03-04", "I quit choir practice.", "t1")
    assert "note:1" in {f.key for f in store.facts()}


def test_what_her_mind_drew_closes_under_its_own_name(store):
    store.learn("learned:olives", "learned", "He detests olives.", at=1.0)
    tell(store, "2026-03-04", "Olives are fine now, actually.", "t1")
    assert "learned:olives" not in {f.key for f in store.facts()}
    store.learn("learned:choir", "learned", "He goes to choir practice.", at=2.0)
    tell(store, "2026-03-05", "I quit choir practice.", "t2")
    assert "learned:choir" not in {f.key for f in store.facts()}
    assert [r[0] for r in store.db.execute("SELECT key FROM fact_history WHERE text LIKE '%choir practice%'")] == ["learned:choir"]


def test_his_in_her_own_note_is_theirs(store):
    store.learn("learned:pottery", "learned", "He has his pottery class on Friday.", at=1.0, event_on="2026-03-06")
    tell(store, "2026-03-04", "My pottery class is not Friday, it's Saturday.", "t1")
    assert {f.key: f.event_on for f in store.facts()}["learned:pottery"] == "2026-03-07"


def test_an_event_that_has_been_is_closed_not_moved(store):
    tell(store, "2026-03-02", "My dentist appointment is on Tuesday.", "t1")
    key = standing(store, "t1")[0][0]
    tell(store, "2026-03-04", "The dentist appointment changed to Friday.", "t2")
    assert key not in {f.key for f in store.facts()}


def test_a_job_they_nearly_took_is_no_job(store):
    tell(store, "2026-03-04", "If I started at Kestrel Books, I'd need a car.", "t1")
    assert [f for f in store.facts() if f.key == "work"] == []


def test_finished_under_an_if_is_not_finished():
    assert _finished("If it rains, I'm finished with the fence.") == []
    assert _finished("I'm finished with the fence.") == [["fence"]]


def test_only_their_own_due_thing_settles_its_question(store):
    tell(store, "2026-03-02", "My grant form is due on Friday.", "t1")
    tell(store, "2026-03-02", "Dad's visa form is due on Friday.", "t2")
    assert [t.state for t in store.threads()] == ["open", "open"]
    tell(store, "2026-03-04", "The grant form is done.", "t3")
    tell(store, "2026-03-04", "I finished the visa form.", "t4")
    assert [t.state for t in store.threads()][:2] == ["settled", "open"]


def test_called_off_without_a_word_of_it_before(store):
    tell(store, "2026-03-04", "The village fete on Friday is cancelled.", "t1")
    assert [f for f in store.facts() if f.event_on] == []
    store.clock = lambda: datetime.fromisoformat("2026-03-06T10:00").timestamp()
    assert any("village fete" in got for got in store.recall("Am I free tonight?", skip_recent=0).facts)


def test_the_day_left_free_is_no_event(store):
    tell(store, "2026-03-02", "I have a choir concert on Saturday.", "t1")
    tell(store, "2026-03-04", "The choir concert is cancelled, so I'm free Saturday.", "t2")
    assert [f for f in store.facts() if f.event_on] == []


def test_a_plan_beside_a_move_is_asked_about_too(store):
    tell(store, "2026-03-02", "My dentist appointment is on Thursday.", "t1")
    tell(store, "2026-03-03", "The dentist appointment moved to Friday. My job interview is on Thursday.", "t2")
    assert sorted(t.event_on for t in store.threads() if t.state == "open") == ["2026-03-05", "2026-03-06"]


def test_their_answer_opens_no_new_question(store):
    tell(store, "2026-03-02", "My job interview is on Tuesday.", "t1")
    tell(store, "2026-03-04", "The job interview went well, they'll ring me on Friday.", "t2")
    assert [t.state for t in store.threads()] == ["settled"]


def test_someone_elses_taste_turns_none_of_theirs(store):
    tell(store, "2026-03-02", "I hate green olives.", "t1")
    held = [f.text for f in store.facts()]
    tell(store, "2026-03-04", "Dad thinks the green olives are fine now.", "t2")
    assert held and held == [f.text for f in store.facts()][:len(held)]
    tell(store, "2026-03-05", "Green olives are fine now, actually.", "t3")
    assert not set(held) & {f.text for f in store.facts()}
