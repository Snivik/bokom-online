# 0006: How well a bot drives depends on how far it is from the people

**Status:** Accepted, 2027-01-01. That bots get better when they are behind and worse when they are ahead is the owner's wish. How it is done is Claude's choice, and the numbers may be tuned without asking.

## Decision
The owner's words, 2027-01-01: the bots' skill should depend on the distance to the player, so that «игрок оказывался в вечной борьбе». So each bot has a `heart` from -1 (takes it easy) to 1 (gives it all), worked out from how many metres the people are ahead of it (`RaceBot.feel`).

- **It changes how they drive, not what they drive.** Far behind they brake later, take bends faster, pass with less room to spare and make no mistakes. Far ahead they brake early, do not go so fast, and now and then get a corner wrong. Close to somebody each is simply itself. Grip is always everybody's own.
- **One thing is not driving:** up to 6% more engine (`HELP`), only for a bot that is far behind and more than 130 m from every person. Nobody can see it, and it is gone before they meet.
- **Nobody is given a win.** Over the last 500 m the heart cares less and less, and each bot drives as well as it does by nature. That is a bit worse than a good driver and a bit better than a weak one.
- **With several people, the nearest count most** (1 over the distance squared). A bot fights whoever is around it. Somebody alone at the front or far behind does not drag the whole field along.
- **Nobody is moved where a person can see it.** A bot that is stuck gets out by itself, as people do. Only after that has failed, and only out of sight, is it set down further on.

## Why
Before, bots crashed or got stuck and the player drove alone: there was somebody within 5 seconds for less than half of the way. The rule that bots at the back are a bit faster was there, but it was small (4%) and did nothing for those who stood.

## The other ways
- **More engine or grip for those behind**, as many racing games do. One sees it at once when somebody flies past on a straight.
- **Setting them down closer to the player.** The owner would notice, and friends would see it from another car.
- **The same skill always**, and only fewer mistakes. Honest, but a weak driver would be alone at the back and a good one alone in front.
