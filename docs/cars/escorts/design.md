# The cars of a motorcade

Made in the night to 2027-01-02. The owner asked for a motorcade that guards its car, quacks, squeezes and rams, with "normal, realistic" cars that copy nobody. That evening they said of the bus and the ploughs: «они должны сильно напоминать московские [...] Можно сделать пародийный раскрас какой, но надо сохранять отечественный вайб» (they should strongly remind one of Moscow's; the paint may be a parody, but the domestic feel has to stay). The same is done here: **the manner of a government motorcade is kept, and what one sees in it is changed.**

All of them are Амбары for the state, with the face of our make (docs/decisions/0008): round headlamps, slats in the shape of a roof, the barn on red.

| file | in the game | what it is |
|---|---|---|
| `limousine.py` | `long_saloon`, guarded | 6.6 m and square as a chest of drawers, three windows on each side, a thick rear pillar. Where others put a temple as a radiator it has the front of a barn in chrome. Curtains, three aerials, a blue bucket lamp on the roof |
| `chief.py` | `big_saloon`, guarded | the same without its middle |
| `guard.py` | `box_offroader` | a black box on tall wheels, slits for windows, two steel beams before its nose to ram with and two along each side to lean on people with. On the spare wheel the head of a drake, for those behind it |
| `patrol.py` | `patrol_saloon` | a plain square saloon in white with a lamp board, a blue board along the doors, and **КРЯ** (quack) where everybody expects three other letters |
| `patrol_suv.py` | `patrol_suv` | the box in the same livery |
| `manor.py` | `big_suv`, parked | the box for those who live there: longer, in lacquer and chrome |

The escort van, the coupe and the estate of the luxury village are ordinary street cars in other colours.

**The emblem is a drake's head** in a white field: green, with the white ring, an orange bill and a brown breast. Motorcades quack («крякают»), so it explains itself. No coat of arms, no star, no eagle, no flag, and no word that a real police force uses.

What was wrong with the shapes before: the patrol cars carried the real letters and the stripes of the Russian road police, and the box offroader, the state limousine and the big SUV each followed one real car closely enough to be named.

A first round of shapes, sleek and with boards of light for lamps, was dropped the same evening: it could have been from anywhere.

Letters are drawn from Noto Sans Black (Open Font License). Their materials have own numbers from 48 on, in `game/car/street/escorts.json`, as with the trucks.

## Approved, and into the traffic (2027-01-01)
The owner: «Смешно да, крякалки. Норм, делаем. Можно эти же машины без полицейской аттрибутики в пул NPC отправить.» (funny, yes, quackers. Good, we do it. The same cars without the police things can go into the pool of NPCs.) So shapes, КРЯ and the drake stay, and `square.py`, `box.py` and `long_car.py` are the patrol saloon, the box and the limousine without stripe, letters, duck, lamps and beams. About a quarter of the saloons and crossovers become one of them (`KitEscort.instead_of`); a black box and the limousine are rare. They are ordinary cars: a `CarLook`, no lamps, in no convoy.
