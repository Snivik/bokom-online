# What an escort car's siren and horn sound like, measured 2027-01-01

For `game/night_drive/sirens.gd`. The owner sent two recordings of real signal units (21 s and 15 s) and said of the game's first sounds: «Вот держи настоящие крякалки и сирены, а не то что у тебя там.» (here are real quackers and sirens, not what you have there). Nobody knows their licence, so **neither they nor pieces of them are in this repository or in the game**. The game makes its sounds from the numbers below.

## The horn ("крякалка")
- **66.8 knocks a second**, the same in both recordings. It does not glide. The overtones of that explain 91 to 98% of the sound.
- Strongest overtones: 602 and 669 Hz, then 802, 936, 1136 and 1203 Hz within 6 dB. Those between are 10 to 20 dB weaker, and there is a hole at 1470 to 1600 Hz. Both recordings agree on that up to about 2 kHz; above it one is much duller than the other.
- On within 5 ms, off within about 25 ms.
- Rhythms: four or five short ones (0.09 to 0.14 s, one every 0.21 to 0.23 s), short and long (0.17 and 0.4 s), long and short, three that get longer (0.18, 0.23, 0.27 s).
- **A deeper one**, 43.1 knocks a second, strongest at 690 to 730 Hz, held for 0.6 s in one of the recordings. The game uses it before a ram.

## The siren
- **Howl, a tap on the button:** up to about 640 or 680 Hz within 0.06 s, then down, by half in 0.4 s and faster later, to about 155 to 185. Struck again on the way, once or twice.
- It is nearly a square tone out of a small speaker. At 600 Hz the third overtone is 12 dB below the base, at 400 Hz as loud, at 220 Hz 11 to 14 dB above it: the speaker swallows the lows, and the snarl stays.
- **Wail:** 530 to 1532 Hz in 1.1 s, then down to 250 in 1.5 s. Nearly pure.
- **Yelp:** 800 to 1230 Hz in 0.1 s, every 0.187 s, with short gaps between, in groups of 3 to 11.
- None of it is a loop: somebody plays with the buttons, and horn and yelp sound at the same time.

## What is around it
- **The street answers for a long time:** after a quack the sound is 8 to 13 dB down for the first tenth of a second, 16 to 19 dB after 0.3 to 0.5 s and about 30 dB after 0.9 s. Nearly all of that lies between 500 and 1800 Hz.
- **The amplifier is driven too far.** The closer recording is nearly flat on top (its peaks are 1.15 to 1.4 times its average), and the overtones stay strong up to 9 kHz: 12 to 19 dB below the strongest.
- Ours against the closer recording, in 14 bands from 60 Hz to 9 kHz: the quack is within 3 dB everywhere, its pitch the same to 1 Hz; howl and yelp peak within 3%.

## Two traps
- ffmpeg's `showspectrumpic` with `stop=5000` draws every tone too high: by 155 Hz in a picture 500 high, by about 20 in one 400 high. Two pictures of different height cannot be compared (found with known tones). Draw known tones beside anything read off such a picture.
- The pulse rate of a buzz cannot be read off it either: from the picture it looked like 130, which is twice the truth. Measure it in the recording.
