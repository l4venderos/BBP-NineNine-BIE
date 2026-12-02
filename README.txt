BBP NINENINE Any Date  (Baldi's Basics Plus 0.7 ONLY)
=======================================================
The NINENINE secret only exists in BB+ 0.7. The game checks that the real date is
9 September 2024 (DateTime.Now month 9, day 9, year 2024). This BepInEx plugin
patches that check at run time so the game always sees 2024-09-09 - no need to
change your PC clock, and the game files are NOT modified.

INSTALL
1. You need BB+ version 0.7. Newer versions removed the secret, so this does nothing there.
   (Wiki lists the 0.7 Windows depot manifest as 777806547567658135 - you can fetch it with
    the Steam console command:  download_depot 1275890 1275891 777806547567658135 )
2. Extract this folder inside the 0.7 game folder (next to BALDI.exe) and run compile.bat.
   It installs BepInEx 5 only if missing, builds the plugin, copies it to BepInEx\plugins.
3. Start the game. In BepInEx\LogOutput.log you should see "Date check patched in ...".
   Then follow the usual NINENINE steps (name your save NINENINE and wait).

CONFIG: BepInEx\config\local.bbp.nineninedate.cfg
 - Enabled   : turn the spoof off to use the real date again
 - SpoofDate : yyyy-MM-dd the game sees (keep 2024-09-09)

If the log says "No date check found", you are not on 0.7 or the check works differently
than expected - send me the log.
