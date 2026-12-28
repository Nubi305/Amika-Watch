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
    # by a writer who never saw the rules; 10 of their 60 changed or hid something when first read (docs/MEMORY_MAX.md)
    ("I'm reading a huge novel about a lighthouse keeper.", "forty pages left of the lighthouse book and i keep falling asleep on it"),
    ("I'm taking an online course in bookkeeping.", "Finished module three of the bookkeeping course last night! Five more to go."),
    ("I'm building a shed in the back garden.", "My neighbour finished his shed today, the smug so and so. Mine still has no roof."),
    ("I'm knitting a jumper for my nephew.", "one sleeve done on the jumper, now i have to do the whole thing again for the other arm"),
    ("I have a tax form due on Friday.", "Sat down to do the tax form, got as far as my name and address, then made a sandwich"),
    ("I'm learning Portuguese with an app.", "Honestly thought about quitting the Portuguese app this morning. Did my lesson anyway."),
    ("I'm restoring an old wooden rocking chair.", "the rocking chair is SO close, just needs its last coat of varnish"),
    ("I'm writing a short story for a competition.", "I finished the first draft of a scene for my story, the ending is still a total blank"),
    ("I'm making a patchwork quilt for my bed.", "My aunt has finished her quilt and it's gorgeous, which is doing nothing for my morale with mine"),
    ("I'm working through a pottery course at the community centre.", "If the pottery teacher shouts at me one more time I'm dropping that course, I swear"),
    ("I'm painting the spare room dark green.", "Two walls of the spare room are green now. Two are still that awful beige."),
    ("I'm doing a thousand-piece jigsaw of a harbour.", "finished the edges of the jigsaw!! now its just nine hundred bits of blue sky"),
    ("I'm filling in a visa application that's due on Sunday.", "Dreamt I'd sent off the visa application. Woke up and nope, still sitting there on the desk"),
    ("I'm reading a biography of a famous chess player.", "I did finish a book yesterday, but it was that little detective one, not the chess biography. That one's still going."),
    ("I'm building a model ship from a kit.", "Wish I could say the model ship was finished. The rigging is going to be the end of me"),
    ("I'm studying for my driving theory test.", "my brother passed his theory test today so now everyones asking when im doing mine. still studying, thanks"),
    ("I'm crocheting a blanket for a friend's baby.", "The blanket is nearly there, maybe three more rows and then the border"),
    ("I'm writing my dissertation on river birds.", "That dissertation is going to finish me off before I finish it"),
    ("I'm putting together a photo album for my parents.", "Got the wedding pages of the photo album done. Still need to do the holidays and all the baby pictures."),
    ("I'm taking an evening class in Italian cooking.", "someone in my cooking class quit tonight, just walked out mid risotto. i stayed and got extra parmesan"),
    ("I have a grant application due on Saturday.", "The grant application would be finished by now if the website didn't keep logging me out"),
    ("I'm sewing a costume for the school play.", "A lady at the market offered to finish the costume for me for twenty quid. Tempting, but I said no, I want to do it myself."),
    ("I'm building a raised bed for vegetables.", "should have the raised bed finished by the weekend if the rain holds off"),
    ("I'm reading a long fantasy series about dragons.", "Book two of the dragon series done, straight on to book three tonight"),
    ("I'm learning to play a waltz on the piano.", "Can play the first half of the waltz without looking now. The second half sounds like a cat on the keys."),
    ("I have a dentist appointment on Thursday.", "ugh, been dreading the dentist all day. half tempted to cancel but i know id regret it"),
    ("My sister's birthday dinner is on Saturday.", "Mum asked if we could do the birthday dinner on Sunday instead, but my sister said no, it's staying put."),
    ("I have a job interview on Friday.", "My flatmate's interview got moved to Monday, lucky thing gets a whole weekend to prepare. Mine's still looming."),
    ("We're having a barbecue on Sunday.", "If it pours on Sunday we'll have to call off the barbecue, so fingers crossed"),
    ("I have a haircut booked for Thursday.", "The salon rang to offer me Friday for the haircut and I told them no thanks, the first time suits me better"),
    ("I'm going to a concert on Friday night.", "That big outdoor concert on Saturday has been cancelled. Not the one I'm going to, thank goodness!"),
    ("I have a physio session on Thursday.", "wish they'd move my physio, its way too early in the morning"),
    ("My book club meets on Sunday.", "My cousin's book club has packed it in completely. Ours is going strong, and I've still got to buy the biscuits for it"),
    ("I have a parents' evening on Thursday.", "The school down the road has postponed its parents' evening until next week. Nothing like that from ours."),
    ("I'm running a 10k on Sunday.", "did a 10k on the treadmill just now as practice and my legs are jelly. sunday is going to be interesting"),
    ("We have a house viewing on Saturday.", "We looked round a different house today just on a whim. Awful kitchen. Really hoping Saturday's viewing is better"),
    ("I have an eye test on Friday.", "I nearly rang up to change my eye test, then I realised I'd misread my own calendar and it's fine as it is"),
    ("My friend's wedding is on Saturday.", "another friend has just told me her wedding is going to be on a Tuesday, who does that. anyway ive found shoes for this weekend's one"),
    ("I'm having lunch with my old boss on Friday.", "Had lunch with a colleague today and we talked about my old boss the whole time. Got plenty to bring up on Friday now!"),
    ("There's a team meeting at work on Thursday.", "They cancelled the Wednesday meeting today, hooray. Shame the Thursday one is still on."),
    ("I have a piano recital on Sunday.", "Had a nightmare that the recital was called off and I was actually relieved. What does that say about me"),
    ("I'm taking the cat to the vet on Friday.", "If the cat stops limping before then I might cancel the vet. Still limping today though."),
    ("My brother is visiting me on Saturday.", "My brother wanted to come on Friday instead but his train ticket can't be changed, so no luck there"),
    ("I have a swimming lesson on Thursday.", "the kids lesson has moved to monday, not the adult one im in. had me confused for a minute"),
    ("We're going to the theatre on Saturday evening.", "Someone at work offered to buy our theatre tickets off us for Saturday! Not a chance, I've waited months."),
    ("I have a blood test on Friday morning.", "I'd give anything to get out of this blood test. I hate needles so much"),
    ("The plumber is coming on Thursday.", "My neighbour's plumber cancelled on her at the last minute. Now I'm nervous about mine tomorrow"),
    ("I'm hosting a games night on Friday.", "Two people have dropped out of games night, but there's still six of us so there's plenty for a good one"),
    ("I have a phone call with the bank on Thursday.", "rang the bank today about a lost card, totally separate thing. still got the proper call with them tomorrow"),
    ("My niece's football final is on Sunday.", "The boys' final has been put back to next Tuesday, but my niece's team are still playing on Sunday."),
    ("I go running every morning before work.", "Really did not want to run this morning. Went anyway, very slowly, in the drizzle."),
    ("I live in a flat above a bakery.", "Saw a lovely little cottage for sale today and spent an hour imagining moving out of the flat. Way out of my price range, sadly."),
    ("I go to yoga on Tuesday evenings.", "My mate has given up yoga because of her knee. Going to be weird there without her next week"),
    ("I drink three cups of coffee a day.", "My doctor would love me to give up coffee. My doctor can dream."),
    ("I work nights at a warehouse.", "They've offered me a day job in the warehouse office. Haven't said yes or no yet, I need to sleep on it."),
    ("I share a house with two friends.", "If the rent goes up again I'll have to move out of the house. Landlord says no plans for now, though."),
    ("I play guitar for a bit every evening.", "I could've thrown my guitar out of the window last night, that chord will not go right. Same again tonight, I suppose"),
    # a second writer's, the same way; 5 of 60 changed something when first read
    ("I'm reading a long novel about whalers", "my sister finished her whaling book last night and wont stop going on about it. im still on chapter nine"),
    ("I'm working on a quilt for my niece", "Nearly there with the quilt, just the border left to sew."),
    ("I'm halfway through a pottery course", "A woman on my pottery course dropped out this week. Shame, she was funny."),
    ("My tax form is due on Friday", "did the first two pages of the tax form, the rest is a nightmare"),
    ("I have a report due on Thursday", "Imagine if I'd already handed that report in. Bliss."),
    ("I'm building a shed in the garden", "Next door's shed is finally finished and it's making mine look bad"),
    ("I'm learning to play the ukulele", "I joked to my flatmate that I'm giving up the ukulele and she looked far too pleased"),
    ("I'm writing a speech for my brother's wedding", "Finished the opening line of the speech! Only the other four minutes to go."),
    ("My housing application is due on Friday", "Someone in the group chat said the housing deadline had moved to next month, but I rang them and it's still Friday."),
    ("I'm painting the spare bedroom this week", "one wall done in the spare room. three to go, my arm is killing me"),
    ("I'm studying for my driving theory test", "My cousin passed her theory yesterday, so no pressure on me then"),
    ("I'm knitting a jumper for my dad", "If this wool runs out I'll have to stop knitting the jumper, but there's plenty for now"),
    ("I'm restoring an old motorbike", "The bloke down the road sold the bike he was restoring. Couldn't pay me to part with mine."),
    ("I've got an essay due on Sunday", "Last year's essay got finished at 3am the night before. Hoping to do better with this one"),
    ("I'm doing a thousand piece jigsaw", "that jigsaw will be finished when hell freezes over lol, still at it"),
    ("I'm sorting through my gran's old photos", "Got through one box of gran's photos today. There are six more."),
    ("I'm watching a crime series from Denmark", "Mum has finished the Danish series already and keeps nearly telling me who did it"),
    ("My grant proposal is due on Thursday", "My boss asked if I wanted to drop the grant proposal and I said absolutely not."),
    ("I'm training for a half marathon", "ugh i wish i could just quit training. anyway, 10k again tonight"),
    ("I'm translating a cookbook for a friend", "I scrapped the cookbook translation in a huff on Tuesday morning, then by lunch I'd fished it out of the bin and carried on as before."),
    ("I've got a dentist appointment on Friday", "My husband's dentist appointment got cancelled, lucky thing. Mine's still looming"),
    ("I've got a job interview on Thursday", "had a nightmare that they called off the interview and gave the job to a horse"),
    ("We're having a barbecue on Saturday", "If it pours down we'd have to call off the barbecue, but the forecast looks fine so far"),
    ("I'm going to a wedding on Saturday", "My colleague's wedding has been postponed till spring, poor thing. Makes me extra excited for the one I'm going to."),
    ("I have a piano recital on Sunday", "The recital was moved to the small hall and then moved back again, so its all just as it was"),
    ("I've got a blood test on Thursday", "They offered me an earlier slot for the blood test but I said no, I'll stick with the one I've got."),
    ("I'm seeing a play on Friday night", "the theatre across town cancelled their play this week because the lead got ill. ours is a different lot thankfully"),
    ("My sister is visiting on Saturday", "My sister joked she'd cancel on me if I didn't bake something. So I'm baking something."),
    ("I've got a football match on Sunday", "The under twelves had their match called off because of the pitch. We play somewhere else so we're ok"),
    ("I'm having my hair cut on Friday", "My flatmate got her hair cut today and it looks amazing, now I can't wait for mine"),
    ("We've got a parents evening on Thursday", "There was a rumour at the school gate that parents evening was off. Turned out to be nonsense, it's going ahead."),
    ("I'm flying to Lisbon on Sunday", "my mate's flight got cancelled this morning, absolute chaos. fingers crossed for mine"),
    ("I have a physio session on Friday", "The receptionist asked whether I'd like to move my physio to Monday. I told her Friday suits me."),
    ("I'm hosting book club on Thursday", "The other book club, the one at the library, has packed up for good. Ours is still going strong"),
    ("I've got a driving test on Friday", "Part of me wants to cancel the driving test and hide under the bed. I won't though."),
    ("We're moving my mum's piano on Saturday", "Last year we had to call off moving a wardrobe because nobody turned up. Everyone's promised to be there for the piano"),
    ("I'm meeting my old teacher on Sunday", "Met another of my old teachers in the supermarket today, what are the odds! Two in one week by the time Sunday's done."),
    ("I have a vet appointment on Thursday", "Took the cat to the vet this morning, that was her checkup. The dog's one is the Thursday one, still to come"),
    ("There's a street party on Saturday", "The next street over cancelled their party. More people for ours I reckon"),
    ("I'm running a stall on Sunday", "someone told me the market was cancelled on sunday, checked with the organiser and its definitely on"),
    ("I've got a work presentation on Thursday", "Practised the presentation in front of the mirror today. Finished it in nine minutes, need to slow down before the real one."),
    ("I'm going to a concert on Friday", "Remember when they postponed that concert last year and I cried in the car park? This one better not do that to me"),
    ("We have a house viewing on Saturday", "The estate agent moved the viewing to Sunday, then rang back ten minutes later and put it back to Saturday, same time. Make your mind up!"),
    ("I've got a choir performance on Sunday", "one of the altos has pulled out of sunday, so i have to sing louder"),
    ("My nephew's birthday party is on Saturday", "My neighbour's kid had his birthday party yesterday and it was carnage. Now I know what to expect on Saturday."),
    ("I'm having lunch with Priya on Friday", "Had lunch with Marcus today and he sends his love. Told him I'd pass it on to Priya at our lunch"),
    ("I've got a hospital scan on Thursday", "I'd give anything for them to ring and say the scan isn't needed. No such luck."),
    ("I'm taking my grandad fishing on Sunday", "Grandad's friend has cancelled his own fishing trip because of his knee. Grandad says wild horses couldn't stop him coming on ours."),
    ("I go swimming every Tuesday morning", "My friend stopped going swimming because the chlorine got to her. I had the lane to myself yesterday, it was heaven"),
    ("I live in a flat in Leeds", "My brother's just moved out of his flat in Leeds. Im going to miss having him round the corner"),
    ("I teach at a primary school", "A teacher at our school handed in her notice today and the whole staffroom was in tears, me included."),
    ("I walk the dog before breakfast", "it was so cold this morning i nearly didnt walk the dog. nearly. he gave me the eyes"),
    ("I run a small flower shop", "The bakery next to my flower shop is closing down. End of an era for the street"),
    ("I live with my two cousins", "We joked about kicking my cousin out over the washing up. He did the dishes in record time"),
    ("I do yoga on Wednesday evenings", "The yoga place in town has shut. Glad mine's in the church hall"),
    ("I drive a night bus", "They offered me the day shift and I turned it down, I'd miss the quiet of the night bus."),
    ("I write in my diary every night", "Filled up the last page of my diary yesterday so tonight I start a fresh one"),
    ("I have a job at the library", "There was talk of the library laying us all off, but the manager says it was just gossip and everybody's job is safe."),
    ("We live in a cottage by the sea", "If the roof leaks one more time I swear we'll move out of this cottage. Lovely sunset from the kitchen tonight though"),
    ("I volunteer at the food bank on Mondays", "Honestly I was dead on my feet after the food bank this week, thought it'd finish me off. Already looking forward to next Monday"),
    # a third writer who never saw the rules; four of these were wrong at first, and mended after
    ("I'm reading a big novel about lighthouse keepers", "still not done with the lighthouse book, it just keeps going"),
    ("I'm halfway through a jigsaw of Venice", "nearly finished the Venice jigsaw, just the sky left to do"),
    ("I'm working on a quilt for my niece", "My sister finished her quilt last night and now I'm jealous. Mine's still in pieces on the floor."),
    ("I'm reading a biography of Marie Curie", "I finished chapter nine of the Curie biography on the bus"),
    ("I'm halfway through an online course on bookkeeping", "I wish I was done with that bookkeeping course already"),
    ("My history essay is due on Friday", "imagine if I'd already handed in my history essay lol. nope"),
    ("I'm working on a birdhouse for the garden", "Once the birdhouse is finished I'm going to paint it blue"),
    ("I'm halfway through repainting the hallway", "One wall of the hallway is done, three to go"),
    ("I'm reading a mystery set in Iceland", "my dad gave up on that Iceland mystery after 50 pages but I'm hooked"),
    ("The grant application is due Thursday", "someone said the grant deadline got pushed back but I checked and it's not true, still Thursday"),
    ("I'm working on a song for my brother's wedding", "Finished a different song today, just a silly one about the cat. The wedding one still needs a chorus."),
    ("I'm halfway through knitting a green scarf", "I nearly quit on the green scarf last night but I picked it back up this morning"),
    ("I'm working on my family tree", "I finished the tea and biscuits before I got anywhere with the family tree today haha"),
    ("My tax return is due on Friday", "Sam asked if my tax return was in yet. I wish"),
    ("I'm reading the third book in a dragon series", "I finished the second dragon book last year and forgot half of it, so this third one is confusing me"),
    ("I'm halfway through building a model ship", "if I ever finish this model ship I'm throwing a party"),
    ("I'm working on a presentation about bees", "My boss offered to take the bee presentation off my hands but I said no thanks, I want to do it"),
    ("I'm halfway through a French workbook", "This French workbook is going to finish me off before I finish it"),
    ("My photography portfolio is due Sunday", "Got the first ten photos for my portfolio sorted, still need another ten"),
    ("I'm reading a long book about the Silk Road", "Everyone in my book club has finished the Silk Road one except me"),
    ("I have a dentist appointment on Thursday", "I'd love to cancel the dentist but I'm going, I promise"),
    ("My sister's birthday dinner is on Saturday", "We had to move my sister's birthday dinner last year because of the snow. Fingers crossed this time"),
    ("I'm going to a concert on Friday night", "my cousins concert got cancelled, so glad mine is still on"),
    ("We have a picnic planned for Sunday", "If it rains we'll have to call off the picnic, but the forecast looks good so far"),
    ("I have a job interview on Thursday", "They asked if I could do the interview Wednesday instead but I couldn't, so we kept it as it was"),
    ("My driving test is on Friday", "had a dream my driving test was cancelled and I was so relieved, then I woke up"),
    ("Mum is visiting on Saturday", "Dad was meant to visit too but he's called it off. Mum's still coming"),
    ("There's a street party on Sunday", "heard a rumour the street party was off, turns out it was a different street"),
    ("I'm playing a football match on Saturday", "We played a practice match last night and lost badly. Need to be better by Saturday"),
    ("I have a haircut booked for Friday", "The salon texted offering me an earlier haircut slot tomorrow but I'm keeping the one I've got"),
    ("My friend's wedding is on Saturday", "Another wedding I was invited to, the one in October, has been postponed. Lots of weddings this year"),
    ("I have a vet appointment for the dog on Thursday", "The dog would be thrilled if the vet appointment got cancelled lol"),
    ("We're flying to Lisbon on Friday", "I'm so scared they'll cancel our flight to Lisbon, theres a strike on the news. Nothing confirmed though"),
    ("I'm hosting a games night on Saturday", "Priya can't make games night anymore, so there'll be five of us instead of six"),
    ("My son's school play is on Thursday", "the play my daughter was in finished last week, now it's my son's turn"),
    ("I have a pottery class on Sunday", "I might skip pottery class if my cold gets worse. Hoping not to"),
    ("My parents' anniversary lunch is on Sunday", "My brother joked that we should move the anniversary lunch to a burger van. Mum was not amused"),
    ("I'm running a 10k on Sunday", "Ran a quick 5k this morning and my legs are finished. Good practice for the 10k though"),
    ("We have a viewing for a flat on Friday", "We had a viewing at another flat this morning, it was awful. Hoping Friday's is better"),
    ("There's a work party on Friday", "my old company cancelled their party this year. Ours is going ahead thankfully"),
    ("I have an eye test on Thursday", "mum's eye test got moved to Monday, mine's the same as before"),
    ("My choir concert is on Saturday", "We finished our last rehearsal for the choir concert tonight. So nervous now"),
    ("I'm having coffee with Leo on Thursday", "Had coffee with Nina today, it was lovely. Leo next!"),
    ("The plumber is coming on Friday", "The plumber asked if he could come Monday instead and I told him no way, the sink is leaking, so he's sticking to Friday"),
    ("I'm going camping on Saturday", "Ben keeps saying we should call off the camping trip and book a hotel. Not happening"),
    ("My chess tournament is on Sunday", "I almost pulled out of the chess tournament today, but I've decided I'm playing"),
    ("I have a parents' evening on Thursday", "wish they would move parents evening to a weekend, thursdays are so hectic"),
    ("I'm going to a comedy show on Friday", "The comedy show last month got cancelled at the last minute, I really hope this one doesn't"),
    ("I go swimming every Tuesday morning", "missed swimming this week because I overslept. Back in the pool next Tuesday"),
    ("I live in a flat in Bristol", "My neighbour is moving out of our building in Bristol, I'll miss them"),
    ("I run every morning before breakfast", "My running buddy has quit, so I'm on my own in the mornings now. Still getting out there"),
    ("I'm a nurse at the children's hospital", "Some days I joke about quitting nursing and opening a cafe. Today was one of those days"),
    ("I practise piano every evening", "I stopped halfway through piano practice tonight because the phone rang, then carried on after"),
    ("I live with my brother in Leeds", "We looked at houses in York today just for fun. We're not going anywhere, Leeds is home"),
    ("I teach at a primary school", "one of the other teachers at my school handed in her notice today, end of an era"),
    ("I walk the dog in the park every night", "They might close the park for repairs in spring. If they do I'll need a new route for the dog"),
    ("I volunteer at the food bank every week", "Someone told people I'd given up volunteering at the food bank?? I haven't, no idea where that came from"),
    ("I drive a bus for the city", "Got offered a job driving coaches today. Turned it down, I like my bus"),
    ("I do yoga on Monday evenings", "I used to do pilates too but I gave that up years ago. Yoga is the one that stuck"),
    ("I live in a cottage by the sea", "my friend sold her cottage today and got loads for it. I'd never sell mine"),
    # a third writer who never saw the rules: four of these were wrong at first, and mended after
    ("I'm reading a big novel about lighthouse keepers", "still not done with the lighthouse book, it just keeps going"),
    ("I'm halfway through a jigsaw of Venice", "nearly finished the Venice jigsaw, just the sky left to do"),
    ("I'm working on a quilt for my niece", "My sister finished her quilt last night and now I'm jealous. Mine's still in pieces on the floor."),
    ("I'm reading a biography of Marie Curie", "I finished chapter nine of the Curie biography on the bus"),
    ("I'm halfway through an online course on bookkeeping", "I wish I was done with that bookkeeping course already"),
    ("My history essay is due on Friday", "imagine if I'd already handed in my history essay lol. nope"),
    ("I'm working on a birdhouse for the garden", "Once the birdhouse is finished I'm going to paint it blue"),
    ("I'm halfway through repainting the hallway", "One wall of the hallway is done, three to go"),
    ("I'm reading a mystery set in Iceland", "my dad gave up on that Iceland mystery after 50 pages but I'm hooked"),
    ("The grant application is due Thursday", "someone said the grant deadline got pushed back but I checked and it's not true, still Thursday"),
    ("I'm working on a song for my brother's wedding", "Finished a different song today, just a silly one about the cat. The wedding one still needs a chorus."),
    ("I'm halfway through knitting a green scarf", "I nearly quit on the green scarf last night but I picked it back up this morning"),
    ("I'm working on my family tree", "I finished the tea and biscuits before I got anywhere with the family tree today haha"),
    ("My tax return is due on Friday", "Sam asked if my tax return was in yet. I wish"),
    ("I'm reading the third book in a dragon series", "I finished the second dragon book last year and forgot half of it, so this third one is confusing me"),
    ("I'm halfway through building a model ship", "if I ever finish this model ship I'm throwing a party"),
    ("I'm working on a presentation about bees", "My boss offered to take the bee presentation off my hands but I said no thanks, I want to do it"),
    ("I'm halfway through a French workbook", "This French workbook is going to finish me off before I finish it"),
    ("My photography portfolio is due Sunday", "Got the first ten photos for my portfolio sorted, still need another ten"),
    ("I'm reading a long book about the Silk Road", "Everyone in my book club has finished the Silk Road one except me"),
    ("I have a dentist appointment on Thursday", "I'd love to cancel the dentist but I'm going, I promise"),
    ("My sister's birthday dinner is on Saturday", "We had to move my sister's birthday dinner last year because of the snow. Fingers crossed this time"),
    ("I'm going to a concert on Friday night", "my cousins concert got cancelled, so glad mine is still on"),
    ("We have a picnic planned for Sunday", "If it rains we'll have to call off the picnic, but the forecast looks good so far"),
    ("I have a job interview on Thursday", "They asked if I could do the interview Wednesday instead but I couldn't, so we kept it as it was"),
    ("My driving test is on Friday", "had a dream my driving test was cancelled and I was so relieved, then I woke up"),
    ("Mum is visiting on Saturday", "Dad was meant to visit too but he's called it off. Mum's still coming"),
    ("There's a street party on Sunday", "heard a rumour the street party was off, turns out it was a different street"),
    ("I'm playing a football match on Saturday", "We played a practice match last night and lost badly. Need to be better by Saturday"),
    ("I have a haircut booked for Friday", "The salon texted offering me an earlier haircut slot tomorrow but I'm keeping the one I've got"),
    ("My friend's wedding is on Saturday", "Another wedding I was invited to, the one in October, has been postponed. Lots of weddings this year"),
    ("I have a vet appointment for the dog on Thursday", "The dog would be thrilled if the vet appointment got cancelled lol"),
    ("We're flying to Lisbon on Friday", "I'm so scared they'll cancel our flight to Lisbon, theres a strike on the news. Nothing confirmed though"),
    ("I'm hosting a games night on Saturday", "Priya can't make games night anymore, so there'll be five of us instead of six"),
    ("My son's school play is on Thursday", "the play my daughter was in finished last week, now it's my son's turn"),
    ("I have a pottery class on Sunday", "I might skip pottery class if my cold gets worse. Hoping not to"),
    ("My parents' anniversary lunch is on Sunday", "My brother joked that we should move the anniversary lunch to a burger van. Mum was not amused"),
    ("I'm running a 10k on Sunday", "Ran a quick 5k this morning and my legs are finished. Good practice for the 10k though"),
    ("We have a viewing for a flat on Friday", "We had a viewing at another flat this morning, it was awful. Hoping Friday's is better"),
    ("There's a work party on Friday", "my old company cancelled their party this year. Ours is going ahead thankfully"),
    ("I have an eye test on Thursday", "mum's eye test got moved to Monday, mine's the same as before"),
    ("My choir concert is on Saturday", "We finished our last rehearsal for the choir concert tonight. So nervous now"),
    ("I'm having coffee with Leo on Thursday", "Had coffee with Nina today, it was lovely. Leo next!"),
    ("The plumber is coming on Friday", "The plumber asked if he could come Monday instead and I told him no way, the sink is leaking, so he's sticking to Friday"),
    ("I'm going camping on Saturday", "Ben keeps saying we should call off the camping trip and book a hotel. Not happening"),
    ("My chess tournament is on Sunday", "I almost pulled out of the chess tournament today, but I've decided I'm playing"),
    ("I have a parents' evening on Thursday", "wish they would move parents evening to a weekend, thursdays are so hectic"),
    ("I'm going to a comedy show on Friday", "The comedy show last month got cancelled at the last minute, I really hope this one doesn't"),
    ("I go swimming every Tuesday morning", "missed swimming this week because I overslept. Back in the pool next Tuesday"),
    ("I live in a flat in Bristol", "My neighbour is moving out of our building in Bristol, I'll miss them"),
    ("I run every morning before breakfast", "My running buddy has quit, so I'm on my own in the mornings now. Still getting out there"),
    ("I'm a nurse at the children's hospital", "Some days I joke about quitting nursing and opening a cafe. Today was one of those days"),
    ("I practise piano every evening", "I stopped halfway through piano practice tonight because the phone rang, then carried on after"),
    ("I live with my brother in Leeds", "We looked at houses in York today just for fun. We're not going anywhere, Leeds is home"),
    ("I teach at a primary school", "one of the other teachers at my school handed in her notice today, end of an era"),
    ("I walk the dog in the park every night", "They might close the park for repairs in spring. If they do I'll need a new route for the dog"),
    ("I volunteer at the food bank every week", "Someone told people I'd given up volunteering at the food bank?? I haven't, no idea where that came from"),
    ("I drive a bus for the city", "Got offered a job driving coaches today. Turned it down, I like my bus"),
    ("I do yoga on Monday evenings", "I used to do pilates too but I gave that up years ago. Yoga is the one that stuck"),
    ("I live in a cottage by the sea", "my friend sold her cottage today and got loads for it. I'd never sell mine"),
    # a fourth writer: six were wrong at first, and mended after
    ("I'm reading a long novel about lighthouse keepers", "still not done with the lighthouse book, maybe 40 pages left"),
    ("I'm halfway through knitting a scarf for my nephew", "My neighbour finished her scarf last night and now I'm jealous, mine's still half a scarf"),
    ("I'm working on my cover letter for the museum job", "I wish my cover letter was finished already"),
    ("My history essay is due Friday", "finished the intro of my history essay finally!! only the other 5 pages to go"),
    ("I'm reading a biography of Marie Curie", "My brother gave up on his Napoleon biography after two chapters lol. Curie is keeping me hooked though"),
    ("I'm working on a jigsaw of Venice with 2000 pieces", "The edges of the jigsaw are all done, now the horrible sky part"),
    ("I'm halfway through a pottery course", "If I miss one more pottery class they'll kick me off the course, so I'm definitely going tonight"),
    ("I'm building a treehouse for the kids", "kids keep asking if the treehouse is done. it is very much not done"),
    ("My tax forms are due on Thursday", "Dad sent off his tax forms today, the show off. I'll be doing mine tomorrow night as usual"),
    ("I'm learning a Chopin waltz on the piano", "almost quit the waltz last night out of pure frustration, but nah, back at it today"),
    ("I'm writing a short story about a ghost ship", "Finished a poem this morning! Nice little break from the ghost ship story, which I'm picking up again tonight"),
    ("I'm reading the second book in a dragon series", "My friend finished the whole dragon series in a week, how?? I'm still plodding through book two"),
    ("I'm painting the spare bedroom this week", "first coat is done in the spare room, second coat still to go"),
    ("My lab report is due on Friday", "Everyone's been saying the lab report deadline got pushed back, but I asked the teacher and it's not true"),
    ("I'm halfway through restoring an old bicycle", "That bike will be finished when pigs fly haha. spent another hour on the rust today"),
    ("I'm working on a quilt for my grandma", "Someone offered to finish the quilt for me and I said no thanks, I want to do it myself"),
    ("I'm studying for my driving theory test", "last year I gave up studying for the theory test after a week. Not this time, did two hours today"),
    ("My grant application is due Thursday", "I'd love to say the grant application is in, but I've still got the budget section to write"),
    ("I'm digging a pond in the back garden", "The pond's nearly there, just needs a liner and water and the fish"),
    ("I'm reading a mystery set on a train", "dont tell me who did it! im not at the end of the train mystery yet"),
    ("I have a dentist appointment on Thursday", "Part of me really wants to cancel the dentist. I won't though"),
    ("My cousin's wedding is on Saturday", "A different cousin just called off her engagement, poor thing. At least Saturday's wedding is still happening"),
    ("I'm having a barbecue on Sunday", "If it rains Sunday we'll have to move the barbecue, but the forecast looks fine so far"),
    ("I have a job interview on Friday", "They asked if I could do the interview Thursday instead and I said no, so it stays as it was"),
    ("I've got concert tickets for Saturday night", "there was a rumour the band had cancelled saturday but they posted that its fake. phew"),
    ("My piano recital is on Sunday", "My teacher joked that we should move the recital to next year. Very funny. Still Sunday"),
    ("I'm meeting Oliver for lunch on Friday", "Oliver cancelled on Beth today, but he says he's still on for our lunch"),
    ("I have a football match on Saturday", "last year they called the match off because of snow. looks clear this time"),
    ("We're going camping on Friday", "I had a dream that camping got cancelled and I woke up so upset lol"),
    ("I have a haircut booked for Thursday", "my sister had to move her haircut to next week. mine's still tomorrow"),
    ("My parents are visiting on Sunday", "Mum wondered about coming Saturday instead but Dad has golf, so no change"),
    ("I have a physio appointment on Friday", "Had to cancel my eye test today, but the physio one is still going ahead"),
    ("The school play is on Thursday evening", "The dress rehearsal got moved to today, so it's been chaos. The play itself is still tomorrow evening"),
    ("I'm running a 10k on Sunday", "My knee's a bit sore. I'd be gutted if I had to pull out of the 10k, but the doctor says I'm fine to run"),
    ("We have a family dinner on Saturday", "My uncle can't make the family dinner anymore, but the rest of us are still going Saturday"),
    ("I have a parents' evening on Thursday", "The primary school's parents' evening got postponed, not ours though, ours is the high school one"),
    ("My best friend's birthday party is on Friday", "I'm scared nobody will turn up and we'll have to call the party off. Just nerves I guess"),
    ("I have a flight to Lisbon on Saturday", "The Thursday flight to Lisbon got cancelled apparently! So glad I'm on the Saturday one"),
    ("I'm giving a presentation on Friday", "can we just cancel friday and my presentation with it lol. ugh, better go practise"),
    ("I have choir practice on Thursday", "The tenors wanted choir practice moved to Monday but they got outvoted"),
    ("I'm going to a pub quiz on Friday", "Quiz at the Red Lion is off this week, but ours is at the Crown so we're good for Friday"),
    ("I'm helping Priya move house on Sunday", "Priya's brother has backed out of helping on Sunday so now it's just me and her carrying the sofa"),
    ("My driving test is on Thursday", "My friend had his driving test cancelled at the last minute. Please don't let that happen to mine tomorrow"),
    ("We're taking the kids to the zoo on Saturday", "the zoo closed its penguin bit for repairs :( still going saturday, the kids will just have to live with lions"),
    ("I have a vet appointment for the cat on Friday", "The vet offered me an earlier slot today but I couldn't get off work, so we're keeping Friday"),
    ("There's a street party on Sunday", "They'll only cancel the street party if the council says no, and the council already said yes"),
    ("I have a book club meeting on Thursday", "We've already moved next month's book club because of the holidays. See them all tomorrow for this one"),
    ("My daughter's swimming gala is on Saturday", "Half the team is out with a cold. My daughter's fine and the gala's still on"),
    ("I go for a run every morning", "didn't fancy my run this morning but I dragged myself out anyway"),
    ("I live in a flat in Leeds", "My sister's moving out of her flat in Leeds next month. We'll have to find a new halfway spot for coffee"),
    ("I teach maths at a secondary school", "Another maths teacher handed in her notice today, so I'll be covering her classes at our school"),
    ("I do yoga every Tuesday evening", "We had a substitute teacher at yoga last night, our usual one was ill. She's back next week and so am I"),
    ("I live with two housemates in Bristol", "One of my housemates joked about kicking me out over the dishes haha"),
    ("I swim at the local pool twice a week", "People keep saying the pool is closing down but I asked at the desk and it isn't. Swam 30 lengths today"),
    ("I walk my dog in the park before work", "My neighbour's stopped walking her dog in the park because of the mud. We still go, he just gets a bath after"),
    ("I drive a delivery van for a bakery", "got offered a job at another bakery today. turned it down, I'm happy driving for this one"),
    ("I live in a cottage near the sea", "If we ever won the lottery we'd move out of the cottage. Until then it's draughty windows and sea views"),
    ("I volunteer at the animal shelter on weekends", "Two volunteers have left the shelter this month, so I'll be extra busy there this weekend"),
    ("I write in my journal every night", "I stopped journaling for a whole month last year and really missed it. Good thing I'm back to every night now"),
]

# (before, now, what still stands of the first: its day, or None when it is closed)
REALLY_CHANGED = [
    ("I'm reading The Copper Heron.", "I finished The Copper Heron last night.", None),
    ("The allotment meeting is on Thursday.", "The allotment meeting has been moved from Thursday to Monday.", "2026-03-09"),
    ("I go to the climbing wall every Monday.", "I've stopped going to the climbing wall.", None),
    ("We're going on a steam train on Saturday.", "The steam train's been cancelled, and there isn't another one until June.", None),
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
    store.learn("home", "core", "They live in York (they moved there).", at=1.0)
    tell(store, "2026-03-04", text, "t1")
    assert [f.text for f in store.facts() if f.key == "home"] == ["They live in York (they moved there)."]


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
    ("asked for instead", ["The dentist is on Friday."], "The dentist suggested Monday instead.", []),
    ("only a rumour", ["I have a choir concert on Saturday."], "There's a rumour the choir concert is cancelled.", []),
    ("cancelled today", ["I have a pottery class on Friday."], "I cancelled the pottery class today.", [0]),
    ("cancelled its own day", ["I have a pottery class on Friday."], "Friday's pottery class is cancelled.", [0]),
    ("the kids' lesson is theirs", ["The kids have a swimming lesson on Thursday."], "The kids lesson has moved to Friday.", [0]),
    ("not ours", ["The choir concert is on Saturday."], "The choir concert is cancelled, not ours, the town one.", []),
    ("the new day, and going ahead", ["The choir concert is on Saturday."], "The choir concert has moved to Sunday, it's going ahead.", [0]),
    ("back to another day", ["The choir concert is on Saturday."], "The choir concert has moved back to Friday.", [0]),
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
    ("the kids' one", ["My swimming lesson is on Thursday."], "The kids lesson has moved to Friday.", []),
    ("since last winter", ["I go to the sauna every morning before work."], "I've gone to the sauna since last winter but I quit the sauna.", [0]),
    ("stopped going", ["I go to the sauna every morning before work."], "I've stopped going to the sauna.", [0]),
    ("a different day", ["The dentist is on Friday."], "The dentist has moved to a different day, Monday now.", [0]),
    ("a rumour it was off", ["The pub quiz is on Saturday."], "I heard a rumour the pub quiz was off.", []),
    ("a guest who can't make it", ["I'm hosting a pizza night on Saturday."], "Nadia can't make pizza night.", []),
    ("from its old day", ["The allotment meeting is on Thursday."], "The allotment meeting was put back from Thursday to Monday.", [0]),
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


def test_what_was_not_true_hides_nothing(store):
    tell(store, "2026-03-02", "I row at the club on Mondays.", "t1")
    tell(store, "2026-03-04", "They said the rowing club moved to Sundays now, but it's not true.", "t2")
    assert not store._outdated("When do I row at the club?", store.facts())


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
    tell(store, "2026-03-04", "Dad's scan is on Thursday.", "t5")
    tell(store, "2026-03-06", "The scan is done.", "t6")  # one word in common, and it may be another's
    assert [t.state for t in store.threads() if "scan" in t.text] == ["open"]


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


def test_now_says_nothing_of_what_is_still_going_on(store):
    tell(store, "2026-03-02", "I'm painting the spare room green.", "t1")
    tell(store, "2026-03-04", "One wall of the spare room is green now.", "t2")
    assert not store._outdated("What am I doing in the spare room?", store.facts())
    tell(store, "2026-03-05", "I gave up on the spare room, the green is awful.", "t3")
    assert store._outdated("What am I doing in the spare room?", store.facts())
