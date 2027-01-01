# Race bots: an eternal fight

Asked for on 2027-01-01, after the first races in free roam. Bots got stuck and the player drove alone. In the owner's words:

> Наверное это какая-то мировая проблема, но хочется, чтобы гонки с ботами ощущались больше как гонки с людьми.
> Из простых вещей надо сделать так, чтобы их "скилл" варьировался в зависимости от того как они далеко. Если сильно отстают, то нагоняют легко, если опережают, то пусть застрянут где случайно или в целом сбавят темп. Прогрессивно, но глобально желательно сделать так, чтобы игрок оказывался в вечной борьбе.
> Из очевидного боты часто упарываются в снег или в другие машины и никак эту проблему не решают, просто тупят упершись в сугроб. Наверное нужно как-то включать режим "восстановления", чтобы они лучше понимали, что делать. В снегоуборочные они в гонки тоже упоролись всей толпой, а не филиграмно обогнали.

They also want more traffic on highways and avenues, enough to weave through, and the yards left as they are.

**Why:** a race is fun as long as somebody is near. Bots should feel like people: different from each other, with mistakes, but not stupid.

**How to apply:** change how a bot drives before giving it anything a player does not have, and never let anybody see help ([decision 0007](../docs/decisions/0007-bots-fight.md)). Judge a change with `tools/field.py` over all routes: one race proves nothing. What the numbers cannot say is whether it feels like people; only the owner can. They took 0.1.0 home to drive on the evening of 2027-01-01 («Давай запушим, я скачаю на маке и погоняю оффлайн, а ты пока доделаешь че хочешь») and asked that getting free takes "a few seconds"; it takes 8 on average now, 3 of them standing. When one bot is far behind and yet never stood, write down its pedals and engine: that is how the clutch that caught itself was found. Chases are meant to stay as hard as they were ([free roam](free-roam.md)).
