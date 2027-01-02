BOKOM ONLINE
Sideways through a Moscow night. An early version.
It opens straight in free roam. The first start can take a minute or more and may
look stuck, because the graphics are being prepared. Later starts are quicker.

START
1. Unpack the whole folder. Keep BokomOnline.x86_64 and BokomOnline.pck together.
2. Run BokomOnline.x86_64: double-click it, or in a terminal in this folder
       ./BokomOnline.x86_64
Nothing needs to be installed. If your file manager only shows the file, allow it
to run in its properties. In Steam it can be added as a non-Steam game.

NEEDS
64-bit Linux on an Intel or AMD processor, and a gaming graphics card with up-to-date
drivers that know Vulkan.

KEYS (press T in the game to see them)
W A S D or arrows    Drive             Space   Handbrake
U H  Heater: warmer, cooler            E  Q    Wipers: faster, slower
F    Washer fluid                      R       Back on the road
M    Map                               Mouse   Look around
Esc  Menu: car, other maps            Tab     Sliders for the windows
N B  Stereo: next station, back        O       Stereo on and off
C    Radio, cassette or your own music =  -    Music louder, quieter
A gamepad works too. Put anything on another key or button in the menu, under
Settings, Controls.

SOMETHING TO DRIVE
Races, a rally stage, a drift contest and an errand wait at the roadside. Press M to
see where. Stop beside the people there and honk (G).

WITH FRIENDS
Esc, Main menu, With friends. Type your name, then choose a server from the list.
You see where the others are and can bump into them. All need the same version.

MUSIC
The stereo plays internet radio. Too loud or too quiet? Esc, Settings, Sound. There
you also find the folder for your own music.

THE GLASS
You start with clear windows. Without heat they freeze over from the edges, and
low may not be enough at high speed. High heat melts everything, but hot glass
fogs up. If you only want to look around, press Tab and choose "Always clear".

THIS IS A TEST
Please tell the person who sent it: which graphics card you have, whether it
runs smoothly, and what looks wrong. A screenshot helps a lot.

SOMETHING WRONG?
If it does not start, try the simpler way to draw, which does without Vulkan. It
looks poorer:
    ./BokomOnline.x86_64 --rendering-driver opengl3
The log is in ~/.local/share/godot/app_userdata/Bokom Online/logs

The game is free and must not be sold. See CREDITS.txt and the licences folder.
