# Missions and pearls

Design proposal · [Board mockup](../Previews/Missions.png) · [Try the sample choices](Missions.html)

The local build has a resident, rooms, decorations and cameras. The following rules are a playtest plan. The example balance and trips live only in the mockup. The [concept](../Concept.docx) describes both oyster experiments. Start with the protected version.

## Try three trips

Open the [clickable board](Missions.html) in a browser. The examples use fixed story branches so two people can compare plans. Choose the pearl count to review earnings or reset the example.

- **Garden Getaway** · Try the practice tank with the suggested coat and fins. Pip earns 10. Review the same trip twice. The balance stays at 300.
- **Same goal, different cargo** · Pick Bea’s tank and the filter pipe. Swap the fins for a carry sling. Pip takes a lamp and exits through the pipe, missing the arch. The lamp is temporary and the daily goal stays available if still unpaid.
- **Bedside Delivery** · Choose Bea’s tank and the arch. Bring fins and a sling. Pip delivers the shell, gets a pearl and crosses the camera. The board shows the +3 separately. The camera proves the crossing.

## What the player sees

Put **Missions** and a pearl icon with **290** under the aquarium title, outside the play area. Tapping the number shows recent earnings and purchases. Repeat the spendable count at the top of the board. A pending bonus has its own line and a local reset time. On the widget, keep the view clear for evidence.

**Today** offers two equally valuable goals. Pay the first success once, even across practice and friend visits. A player can retry or switch after a miss. After success, show the earned amount and reset time on both cards. Keep replays available. Offer practice with the right furniture and entrances whenever a friend is unavailable.

| Mission | What earns the reward | What to watch for | Reward |
| --- | --- | --- | --- |
| Garden Getaway | Leave through the garden arch before being tagged. | A long route against the current | 10 pearls |
| Bedside Delivery | Leave a shell beside the bed and get home. | A curious resident may follow Pip. | 10 pearls |
| Find your couch | Locate the missing couch and bring it home. | A sighting may lead to another tank. | Early return |

Recovery appears only while an item is missing. It never uses up the daily reward. Start with 10 pearls per mission so a player at 290 can afford a 300-pearl lamp after either choice. Try 20 if those early purchases feel too slow. Treat the lamp price as a test case. Existing furniture stays available in the prototype.

## One trip

1. Choose a mission, an eligible friend or practice tank, an entrance and two items. Show visible hazards, the cost of getting caught, the exact goal and the reward before sending. Hide trap locations. Offer a peaceful visit when either player has disabled theft.
2. Send Pip. From here the resident chooses a route and reacts to currents, personality, equipment and distractions. A player can watch immediately or return later. Keep the simulation independent of the phone’s frame rate.
3. On visits where both friends allow theft, any object can tempt Pip on either mission. One cargo slot means taking a couch rules out carrying a loose pearl. A delivered gift stays delivered. Getting tagged before escape forfeits the carried prize. The daily mission succeeds only if its own conditions are met.
4. Show the result in separate lines for goal, cargo and evidence. Offer **Replay** and **Plan another visit**. For example, Pip delivered the shell, grabbed a couch, escaped through a side tunnel and crossed a camera. The visitor earns 10 and brings the couch home. The owner sees who passed the camera and an empty outline, but needs footage of the act or an identifying clue to prove who took it.

## Missing items and evidence

Start with a small circle of mutual friends. Test two tanks first, then try up to ten. Allow a pause, peaceful visits and blocking. Limit each owner to one missing object at a time. The owner sees an outline at its last position, the floor, time remaining and revealed leads. A borrowed item can travel farther through the network, keeping its original owner, trail and deadline. Return it on recovery or after 24 hours, whichever comes first. Return it to the main floor if its room is gone.

A recorded crossing identifies a visitor. A matching clue or footage of the theft links that visitor to a specific item. A generic clue such as moss suggests a route. Do not reveal an unknown holder in the board, replay, transaction history, notifications, widget, or accessibility labels. The saved camera window determines the evidence even if the widget never refreshed. A return visit follows the same rules as any other visit.

## Pearl rules for the first test

| Event | Spendable change | Example starting at 290 |
| --- | --- | --- |
| First daily success, friend or practice | +10 | 300 |
| Miss, replay, furniture theft or recovery | 0 | 290 |
| Escape with an eligible oyster pearl | +3 to the visitor | 293 |
| Owner’s daily oyster bonus at reset | +10 to the owner, even after theft | 300 |

Wallet savings stay safe. The oyster takes two beats to open and slows the return swim. Show the possible +3 separately from the daily goal. A qualifying escape can earn both, for +13. One eligible oyster try per visitor per tank each day, with three incoming and three outgoing attempts per player. The first escape closes that oyster for the day. Practice and home oyster glints earn no extra pearls.

## Checks before connecting real friends

- A practice success followed by a friend success, a replay and a relaunch still pays only 10. The next reset offers a fresh pair of missions.
- Two visitors take the last pearl at once. Settle once, credit one visitor 3 and preserve the other attempt. Credit the owner 10 once at reset. A pending amount never increases the displayed spendable balance.
- An unseen theft leaves an outline and no name. A sighting reveals a visitor. Discovering evidence of the theft unlocks the attribution. A second transfer never extends the original deadline.
- If someone changes the published room while a player plans, show a fresh preview and keep the attempt. Use the [architecture’s](../Architecture.docx) unique visit ID, revision checks, atomic settlement and per-player replay filtering. Start with a repeatable local event before adding network writes.
