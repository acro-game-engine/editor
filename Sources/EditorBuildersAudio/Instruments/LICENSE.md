# Built-in instruments: credits and license

Every sample file in this folder is an edited excerpt of a free sample library released under
**CC0 1.0 Universal** (a public domain dedication) or, for the steel drum, **The Unlicense**
(also a public domain dedication). Each library is pinned to the exact commit the files were
taken from; for each one the license was checked by reading the LICENSE file at that commit
(the CC0 ones are the unchanged CC0 1.0 legal code, the steel drum's is the Unlicense text) and
the library's own readme.

| Library | Repository and commit | License | Used for |
|---|---|---|---|
| Versilian Community Sample Library (VCSL) | https://github.com/sgossner/VCSL @ `c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e` | CC0 1.0 (LICENSE) | Grand Piano, Drum Kit, Electric Piano (TX81Z FM piano), Harpsichord, Tenor Sax, Recorder, Harmonica, Vibraphone, Xylophone, Tubular Bells, Kalimba, parts of Hand Percussion and Epic Percussion |
| VS Chamber Orchestra 2: Community Edition (VSCO 2 CE) | https://github.com/sgossner/VSCO-2-CE @ `440300901dfe9275fd84e0b7763af1f8443ae62e` | CC0 1.0 (LICENSE) | the orchestral instruments, Trumpet, Trombone, Tuba, Brass Section, Oboe, Bassoon, Contrabass, the timpani in Epic Percussion |
| Virtuosity Drums (Versilian Studios and Karoryfer Samples) | https://github.com/sfzinstruments/virtuosity_drums @ `9f04cf9a734527edfbb0a4eee1f674e45bbf71bc` | CC0 1.0 (LICENSE) | Rock Kit |
| Karoryfer Shinyguitar | https://github.com/sfzinstruments/karoryfer.shinyguitar @ `57243cca85277dbcc120ce17c6178032f93c80f3` | CC0 1.0 (LICENSE; readme: "open source, you can do whatever you want with it") | Acoustic Guitar |
| Karoryfer Swagbass | https://github.com/sfzinstruments/karoryfer.swagbass @ `9d10fcae71af1975988ddecd5af1c95d372c7355` | CC0 1.0 (LICENSE) | Electric Bass |
| Karoryfer x bigcat Cello | https://github.com/sfzinstruments/karoryfer-bigcat.cello @ `6fd75fbfc1dbb3109bf26220ba1adea46188a18b` | CC0 1.0 (LICENSE) | Cello |
| Karoryfer Hadzi-Fia vowel "a" (sfz legato vocal tutorial) | https://github.com/sfzinstruments/legato_vocal_tutorial @ `fac6461ee4c7f498b23246eced644616fa58d2ec` | CC0 1.0 (LICENSE) | Choir Aahs |
| jSteelDrum (J. Learman) | https://github.com/sfzinstruments/jlearman.SteelDrum @ `dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e` | The Unlicense (LICENSE) | Steel Drum |
| FreePats Spanish Classical Guitar | https://github.com/freepats/spanish-classical-guitar @ `6f4eb1b092acc88f5448cea1a0001bd07b971af8` | CC0 1.0 (LICENSE and README) | Nylon Guitar |
| FreePats Electric Guitar FSBS (clean) | https://github.com/freepats/electric-guitar-FSBS-clean @ `192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91` | CC0 1.0 (LICENSE.txt and README.txt) | Clean Electric Guitar |
| FreePats Electric Guitar FSBS (dist1) | https://github.com/freepats/electric-guitar-FSBS-dist1 @ `bbae17f0ad16f5edd7ec22178d181f3e3f6696fa` | CC0 1.0 (LICENSE.txt and README.txt) | Overdrive Guitar |
| FreePats Button Accordion HN | https://github.com/freepats/button-accordion-HN @ `d70d16456fd99305d1c24c612b205ab38846eb0f` | CC0 1.0 (LICENSE.txt and README.txt) | Accordion |
| FreePats Ukulele | https://github.com/freepats/ukulele1 @ `86d345f6f7b79a106ace98eca0da19b087786dba` | CC0 1.0 (LICENSE.txt and README.txt) | Ukulele |
| FreePats World Percussion | https://github.com/freepats/world-percussion @ `e54eb2912a0d6d4444ab205d52f778e27da0fc96` | CC0 1.0 (LICENSE.txt and README.txt; only its picture.jpg is CC BY, and it isn't used) | Hand Percussion |

The first pack's timpani pitches come from VSCO 2 CE's own SFZ mapping (`Timpani.sfz` on its
`SFZ` branch, commit `6dd651d55dde97fd4028699be9d4481f26917891`).

## Credits

CC0 and the Unlicense ask for nothing, but credit is good manners:

- VCSL and VSCO 2 CE: recorded by Versilian Studios / Sam Gossner (VSCO 2 CE also by Simon
  Dalzell / Ivy Audio, sample cutting by Elan Hickler / Soundemote). VSCO 2 CE's readme asks
  that the samples not be sold on their own, and that improvements be shared; please respect that.
- Virtuosity Drums: Versilian Studios and Karoryfer Samples; played by Austin McMahon on the house
  kit of Virtuosity Musical Instruments, Boston.
- Shinyguitar, Swagbass: played and mapped by D. Smolken (Karoryfer Samples). Cello: Karoryfer
  Samples and bigcat instruments, played by Kamila Borowiak. Hadzi-Fia: Karoryfer Samples.
- jSteelDrum: J. Learman (a steel drum hand-made in Trinidad).
- FreePats (https://freepats.zenvoid.org): Spanish classical guitar and world percussion by
  Roberto (zenvoid.org), with Xavimart and Gonzalo; electric guitars by the FreePats project;
  button accordion recorded by Jeff Stauffer, processed by michael02022; ukulele by Mateusz Dąbrowski.

## What was changed

A few notes per instrument (about every third or fourth semitone), one or two velocity layers,
silence trimmed from the start, long tails cut with a short fade, loop points found and
crossfaded for sustained instruments, mixed to mono (the strings ensemble, choir and brass
section are stereo), levels matched (peaks at -1 dBFS or lower), resampled to 44.1 kHz, pitch
checked against the file names (fine tuning in `tune` where a recording is off), encoded as Ogg
Vorbis. Each `instrument.json` is the sampled instrument (`MusicSampler`) playing them.

Made by mixing CC0 recordings (and so not a recording of a real ensemble):

- **Choir Aahs** is one bass singer (the Hadzi-Fia vowel "a") layered five times: each note mixes
  five neighbouring recordings repitched to the note, a few cents apart, offset by up to 76 ms
  and spread in stereo.
- **Brass Section** mixes French horn, tenor trombone and trumpet sustains (VSCO 2 CE) in unison
  where their ranges allow (the top notes are trumpet only).
- **Rock Kit** mixes Virtuosity Drums' microphones per hit (close kick or snare mic, overheads,
  mid and room mics), with a little EQ on the kick (beater click), snare and toms. Each drum has
  two or three takes, played in turn (round robins), and kick, snare and closed hat have a
  soft and a loud layer. The clap is the Drum Kit's (VCSL).
- **Epic Percussion** reuses the Drum Kit's hats, ride, rim and clap files.

## Files and where each came from

The first pack (VCSL and VSCO 2 CE):

### Church Organ (VSCO 2 CE), 385 KB

- `ChurchOrgan A2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_10.wav
- `ChurchOrgan A3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_22.wav
- `ChurchOrgan A4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_34.wav
- `ChurchOrgan A5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_46.wav
- `ChurchOrgan A6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_58.wav
- `ChurchOrgan C2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_01.wav
- `ChurchOrgan C3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_13.wav
- `ChurchOrgan C4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_25.wav
- `ChurchOrgan C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_37.wav
- `ChurchOrgan C6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_49.wav
- `ChurchOrgan C7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_61.wav
- `ChurchOrgan Ds2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_04.wav
- `ChurchOrgan Ds3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_16.wav
- `ChurchOrgan Ds4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_28.wav
- `ChurchOrgan Ds5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_40.wav
- `ChurchOrgan Ds6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_52.wav
- `ChurchOrgan Fs2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_07.wav
- `ChurchOrgan Fs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_19.wav
- `ChurchOrgan Fs4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_31.wav
- `ChurchOrgan Fs5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_43.wav
- `ChurchOrgan Fs6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Organ/Loud/Rode_Man3Open_55.wav

### Clarinet (VSCO 2 CE), 187 KB

- `Clarinet As3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_A%232_v2_rr1_sum.wav
- `Clarinet As4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_A%233_v2_rr1_sum.wav
- `Clarinet As5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_A%234_v2_rr1_sum.wav
- `Clarinet D3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_D2_v2_rr1_sum.wav
- `Clarinet D4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_D3_v2_rr1_sum.wav
- `Clarinet D5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_D4_v2_rr1_sum.wav
- `Clarinet D6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_D5_v2_rr1_sum.wav
- `Clarinet F3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_F2_v2_rr1_sum.wav
- `Clarinet F4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_F3_v2_rr1_sum.wav
- `Clarinet F5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_F4_v2_rr1_sum.wav
- `Clarinet F6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Clarinet/susLong/DCClar_susLong_F%235_v2_rr1_sum.wav

### Drum Kit (VCSL), 137 KB

- `clap.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Claps/Clap_rr1.wav
- `closedHat.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Hi-Hat%20Cymbal/HiHat_HitC_v3_rr1_Mid.wav
- `crash.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Clash%20Cymbals%202/cymbal_crash2_f1.wav
- `highTom.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Tom%201/Stick/TomH_HitS_v3_rr1_Mid.wav
- `kick.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Bass%20Drum%201/BDrumNew_hit_v5_rr1_Sum.wav
- `lowTom.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Tom%202/Stick/TomL_HitS_v3_rr1_Mid.wav
- `midTom.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Tom%202/Stick/TomL_HitS_v3_rr2_Mid.wav
- `pedalHat.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Hi-Hat%20Cymbal/HiHat_Close_rr1_Mid.wav
- `openHat.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Hi-Hat%20Cymbal/HiHat_HitO_rr1_Mid.wav
- `ride.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Suspended%20Cymbal%201/susCymb1_hit_stick_mp1.wav
- `rim.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Snare%20Drum%2C%20Modern%201/Snare2_stick_v1_rr1_Mid.wav
- `snare.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Snare%20Drum%2C%20Modern%201/Snare2_HitSN_v6_rr1_Mid.wav

### Flute (VSCO 2 CE), 167 KB

- `Flute A4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_A3_v1_1.wav
- `Flute A5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_A4_v1_1.wav
- `Flute A6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_A5_v1_1.wav
- `Flute C4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_C3_v1_1.wav
- `Flute C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_C4_v1_1.wav
- `Flute C6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_C5_v1_1.wav
- `Flute C7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_C6_v1_1.wav
- `Flute E4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_E3_v1_1.wav
- `Flute E5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_E4_v1_1.wav
- `Flute E6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Flute/susNV/LDFlute_susNV_E5_v1_1.wav

### French Horn (VSCO 2 CE), 133 KB

- `FrenchHorn A1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A0_v1_1.wav
- `FrenchHorn A3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A2_v2_1.wav
- `FrenchHorn As2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A%231_v2_1.wav
- `FrenchHorn C2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_C1_v2_1.wav
- `FrenchHorn C4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_C3_v2_1.wav
- `FrenchHorn D3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_D2_v2_1.wav
- `FrenchHorn D5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_D4_v1_1.wav
- `FrenchHorn Ds2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_D%231_v2_1.wav
- `FrenchHorn F3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_F2_v2_1.wav
- `FrenchHorn F5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_F4_v1_1.wav
- `FrenchHorn G2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_G1_v2_1.wav

### Glockenspiel (VSCO 2 CE), 113 KB

- `Glockenspiel C6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_C5.wav
- `Glockenspiel C7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_C6.wav
- `Glockenspiel C8.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_C7.wav
- `Glockenspiel G5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_G4.wav
- `Glockenspiel G6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_G5.wav
- `Glockenspiel G7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Glock/glock_medium_G6.wav

### Grand Piano (VCSL), 2340 KB

- `GrandPiano A0 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%23-1_v2_rr1_Player.wav
- `GrandPiano A0 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%23-1_v4_rr1_Player.wav
- `GrandPiano A1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A0_v2_rr1_Player.wav
- `GrandPiano A1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A0_v4_rr1_Player.wav
- `GrandPiano A2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A1_v2_rr1_Player.wav
- `GrandPiano A2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A1_v4_rr1_Player.wav
- `GrandPiano A6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A5_v2_rr1_Player.wav
- `GrandPiano A6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A5_v4_rr1_Player.wav
- `GrandPiano A7 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A6_v2_rr1_Player.wav
- `GrandPiano A7 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A6_v4_rr1_Player.wav
- `GrandPiano As3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%232_v2_rr1_Player.wav
- `GrandPiano As3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%232_v4_rr1_Player.wav
- `GrandPiano As4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%233_v2_rr1_Player.wav
- `GrandPiano As4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%233_v4_rr1_Player.wav
- `GrandPiano As5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%234_v2_rr1_Player.wav
- `GrandPiano As5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_A%234_v3_rr1_Player.wav
- `GrandPiano C1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C0_v2_rr1_Player.wav
- `GrandPiano C1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C0_v4_rr1_Player.wav
- `GrandPiano C2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C1_v2_rr1_Player.wav
- `GrandPiano C2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C1_v4_rr1_Player.wav
- `GrandPiano C3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C2_v2_rr1_Player.wav
- `GrandPiano C3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C2_v4_rr1_Player.wav
- `GrandPiano C4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C3_v2_rr1_Player.wav
- `GrandPiano C4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C3_v4_rr1_Player.wav
- `GrandPiano C5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C4_v2_rr1_Player.wav
- `GrandPiano C5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C4_v4_rr1_Player.wav
- `GrandPiano C6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C5_v2_rr1_Player.wav
- `GrandPiano C6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C5_v4_rr1_Player.wav
- `GrandPiano C7 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C6_v2_rr1_Player.wav
- `GrandPiano C7 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C6_v4_rr1_Player.wav
- `GrandPiano C8 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C7_v2_rr1_Player.wav
- `GrandPiano C8 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_C7_v4_rr1_Player.wav
- `GrandPiano D3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D2_v2_rr1_Player.wav
- `GrandPiano D3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D2_v4_rr1_Player.wav
- `GrandPiano D4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D3_v2_rr1_Player.wav
- `GrandPiano D4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D3_v4_rr1_Player.wav
- `GrandPiano D5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D4_v2_rr1_Player.wav
- `GrandPiano D5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D4_v4_rr1_Player.wav
- `GrandPiano Ds1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%230_v2_rr1_Player.wav
- `GrandPiano Ds1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%230_v4_rr1_Player.wav
- `GrandPiano Ds2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%231_v2_rr1_Player.wav
- `GrandPiano Ds2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%231_v4_rr1_Player.wav
- `GrandPiano Ds6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%235_v2_rr1_Player.wav
- `GrandPiano Ds6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%235_v4_rr1_Player.wav
- `GrandPiano Ds7 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%236_v2_rr1_Player.wav
- `GrandPiano Ds7 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_D%236_v4_rr1_Player.wav
- `GrandPiano E3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E2_v2_rr1_Player.wav
- `GrandPiano E3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E2_v4_rr1_Player.wav
- `GrandPiano E4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E3_v2_rr1_Player.wav
- `GrandPiano E4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E3_v4_rr1_Player.wav
- `GrandPiano E5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E4_v2_rr1_Player.wav
- `GrandPiano E5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_E4_v4_rr1_Player.wav
- `GrandPiano Fs1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%230_v2_rr1_Player.wav
- `GrandPiano Fs1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%230_v4_rr1_Player.wav
- `GrandPiano Fs2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%231_v2_rr1_Player.wav
- `GrandPiano Fs2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%231_v4_rr1_Player.wav
- `GrandPiano Fs3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%232_v2_rr1_Player.wav
- `GrandPiano Fs3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%232_v4_rr1_Player.wav
- `GrandPiano Fs4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%233_v2_rr1_Player.wav
- `GrandPiano Fs4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%233_v4_rr1_Player.wav
- `GrandPiano Fs5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%234_v2_rr1_Player.wav
- `GrandPiano Fs5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%234_v4_rr1_Player.wav
- `GrandPiano Fs6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%235_v2_rr1_Player.wav
- `GrandPiano Fs6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%235_v4_rr1_Player.wav
- `GrandPiano Fs7 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_F%236_v4_rr1_Player.wav
- `GrandPiano Gs3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%232_v2_rr1_Player.wav
- `GrandPiano Gs3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%232_v4_rr1_Player.wav
- `GrandPiano Gs4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%233_v2_rr1_Player.wav
- `GrandPiano Gs4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%233_v4_rr1_Player.wav
- `GrandPiano Gs5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%234_v2_rr1_Player.wav
- `GrandPiano Gs5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Grand%20Piano%2C%20Kawai/Sustains/GPiano_sus_G%234_v4_rr1_Player.wav

### Harp (VSCO 2 CE), 634 KB

- `Harp A2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_A2_mf.wav
- `Harp A4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_A4_mf.wav
- `Harp A6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_A6_mf.wav
- `Harp B1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_B1_mf.wav
- `Harp B3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_B3_mf.wav
- `Harp B5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_B5_mf.wav
- `Harp C3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_C3_mf.wav
- `Harp C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_C5_mf.wav
- `Harp D2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_D2_mf.wav
- `Harp D4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_D4_mf.wav
- `Harp D6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_D6_mf.wav
- `Harp D7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_D7_f.wav
- `Harp E1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_E1_f.wav
- `Harp E3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_E3_mf.wav
- `Harp E5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_E5_mf.wav
- `Harp F2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_F2_mf.wav
- `Harp F4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_F4_mf.wav
- `Harp F6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_F6_mf.wav
- `Harp F7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_F7_f.wav
- `Harp G1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_G1_mp.wav
- `Harp G3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_G3_mf.wav
- `Harp G5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Harp/KSHarp_G5_mf.wav

### Marimba (VSCO 2 CE), 86 KB

- `Marimba B3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_B2_loud_01.wav
- `Marimba B5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_B4_loud_01.wav
- `Marimba C3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_C2_loud_01.wav
- `Marimba C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_C4_loud_01.wav
- `Marimba C7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_C6_loud_01.wav
- `Marimba F2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_F1_loud_01.wav
- `Marimba F4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_F3_loud_01.wav
- `Marimba F6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_F5_loud_01.wav
- `Marimba G3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_G2_loud_01.wav
- `Marimba G5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Marimba/Marimba_hit_Outrigger_G4_loud_01.wav

### Pizzicato Strings (VSCO 2 CE), 183 KB

- `PizzicatoStrings A4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_A3_v2_rr1.wav
- `PizzicatoStrings B2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_B1_v2_RR1.wav
- `PizzicatoStrings B3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_B2_v2_rr1.wav
- `PizzicatoStrings B5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_B4_v2_rr1.wav
- `PizzicatoStrings C2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_C1_v2_RR1.wav
- `PizzicatoStrings C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_C4_v2_rr1.wav
- `PizzicatoStrings D3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_D2_v2_RR1.wav
- `PizzicatoStrings D4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_D3_v2_rr1.wav
- `PizzicatoStrings D6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_D5_v2_rr1.wav
- `PizzicatoStrings E2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_E1_v2_RR1.wav
- `PizzicatoStrings E5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_E4_v2_rr1.wav
- `PizzicatoStrings F3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_F2_v2_RR1.wav
- `PizzicatoStrings Fs4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_F%233_v2_rr1.wav
- `PizzicatoStrings G2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/pizzT/pizzT_G1_v2_RR1.wav
- `PizzicatoStrings G3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_G2_v2_rr1.wav
- `PizzicatoStrings G5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/Pizz/VlnEns_Pizz_G4_v2_rr1.wav

### Solo Violin (VSCO 2 CE), 281 KB

- `SoloViolin C4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_C4_f.wav
- `SoloViolin C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_C5_f.wav
- `SoloViolin C6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_C6_f.wav
- `SoloViolin C7.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_C7_f.wav
- `SoloViolin E4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_E4_f.wav
- `SoloViolin E5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_E5_f.wav
- `SoloViolin E6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_E6_f.wav
- `SoloViolin G3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_G3_f.wav
- `SoloViolin G4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_G4_f.wav
- `SoloViolin G5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_G5_f.wav
- `SoloViolin G6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Violin/Arco%20Vib/LLVln_ArcoVib_G6_f.wav

### Strings (VSCO 2 CE), 1695 KB

- `Strings A4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_A3_v1.wav
- `Strings A4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_A3_v2.wav
- `Strings B2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_B1_v1_1.wav
- `Strings B2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_B1_v3_1.wav
- `Strings B3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_B2_v1.wav
- `Strings B3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_B2_v2.wav
- `Strings B5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_B4_v1.wav
- `Strings B5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_B4_v2.wav
- `Strings C2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_C1_v1_1.wav
- `Strings C2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_C1_v3_1.wav
- `Strings C5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_C4_v1.wav
- `Strings C5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_C4_v2.wav
- `Strings D3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_D2_v1_1.wav
- `Strings D3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_D2_v3_1.wav
- `Strings D4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_D3_v1.wav
- `Strings D4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_D3_v2.wav
- `Strings D6 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_D5_v1.wav
- `Strings D6 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_D5_v2.wav
- `Strings E2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_E1_v1_1.wav
- `Strings E2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_E1_v3_1.wav
- `Strings E5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_E4_v1.wav
- `Strings E5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_E4_v2.wav
- `Strings F3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_F2_v1_1.wav
- `Strings F3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_F2_v3_1.wav
- `Strings Fs4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_F%233_v1.wav
- `Strings Fs4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_F%233_v2.wav
- `Strings G2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_G1_v1_1.wav
- `Strings G2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Cello%20Section/susvib/susvib_G1_v3_1.wav
- `Strings G3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_G2_v1.wav
- `Strings G3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_G2_v2.wav
- `Strings G5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_G4_v1.wav
- `Strings G5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Violin%20Section/susVib/VlnEns_susVib_G4_v2.wav

### Timpani (VSCO 2 CE), 131 KB

- `Timpani As2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani2_Hit_v3_rr1_Sum.wav
- `Timpani Cs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani3_Hit_v3_rr1_Sum.wav
- `Timpani E3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani4_Hit_v3_rr1_Sum.wav
- `Timpani Fs2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani1_Hit_v3_rr1_Sum.wav
- `Timpani Fs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani5_Hit_v3_rr1_Sum.wav

### Upright Bass (VSCO 2 CE), 174 KB

- `UprightBass A2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_A1_v1_rr1.wav
- `UprightBass As1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_A%230_v1_rr1.wav
- `UprightBass B3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_B2_v1_rr1.wav
- `UprightBass Cs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_C%232_v1_rr1.wav
- `UprightBass D2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_D1_v1_rr1.wav
- `UprightBass E1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_E0_v1_rr1.wav
- `UprightBass E3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_E2_v1_rr1.wav
- `UprightBass Fs2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_F%231_v1_rr1.wav
- `UprightBass G1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_G0_v1_rr1.wav
- `UprightBass Gs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/Pizz/BKCtbss_Pizz_G%232_v1_rr1.wav

The second pack:

### Accordion (FreePats Button Accordion HN), 152 KB

- `Accordion A3.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20A4.flac
- `Accordion B2.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20B3.flac
- `Accordion B4.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20B5.flac
- `Accordion C4.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20C5.flac
- `Accordion D3.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20D4.flac
- `Accordion D5.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20D6.flac
- `Accordion E4.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20E5.flac
- `Accordion Fs3.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20F%234.flac
- `Accordion G4.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20G5.flac
- `Accordion G5.ogg`: https://github.com/freepats/button-accordion-HN/blob/d70d16456fd99305d1c24c612b205ab38846eb0f/Button%20Accordion%20HN%20G6.flac

### Acoustic Guitar (Karoryfer Shinyguitar), 379 KB

- `AcousticGuitar A2 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a2_vl2_rr1_1.wav
- `AcousticGuitar A2 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a2_vl4_rr1_1.wav
- `AcousticGuitar A3 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a3_vl2_rr1_1.wav
- `AcousticGuitar A3 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a3_vl4_rr1_1.wav
- `AcousticGuitar A4 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a4_vl2_rr1_1.wav
- `AcousticGuitar A4 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a4_vl4_rr1_1.wav
- `AcousticGuitar A5 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a5_vl2_rr1_1.wav
- `AcousticGuitar A5 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/a5_vl4_rr1_1.wav
- `AcousticGuitar C3 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c3_vl2_rr1_1.wav
- `AcousticGuitar C3 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c3_vl4_rr1_1.wav
- `AcousticGuitar C4 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c4_vl2_rr1_1.wav
- `AcousticGuitar C4 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c4_vl4_rr1_1.wav
- `AcousticGuitar C5 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c5_vl2_rr1_1.wav
- `AcousticGuitar C5 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c5_vl4_rr1_1.wav
- `AcousticGuitar C6 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c6_vl2_rr1_1.wav
- `AcousticGuitar C6 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/c6_vl4_rr1_1.wav
- `AcousticGuitar E2 v1.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/e2_vl2_rr1_1.wav
- `AcousticGuitar E2 v2.ogg`: https://github.com/sfzinstruments/karoryfer.shinyguitar/blob/57243cca85277dbcc120ce17c6178032f93c80f3/Samples/acoustic/e2_vl4_rr1_1.wav

### Bassoon (VSCO 2 CE), 170 KB

- `Bassoon A2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_A1_v2_1.wav
- `Bassoon As1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_A%230_v2_1.wav
- `Bassoon C3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_C2_v2_1.wav
- `Bassoon C4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_C3_v2_1.wav
- `Bassoon C5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_C4_v2_1.wav
- `Bassoon Cs2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_C%231_v2_1.wav
- `Bassoon Ds4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_D%233_v2_1.wav
- `Bassoon Ds5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_D%234_v2_1.wav
- `Bassoon F2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_F1_v2_1.wav
- `Bassoon G3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_G2_v2_1.wav
- `Bassoon Gs4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Bassoon/sus/PSBassoon_G%233_v2_1.wav

### Brass Section (VSCO 2 CE), 291 KB

- `BrassSection As2.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A%231_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_A%231_v2_1.wav
- `BrassSection As3.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_C3_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A2_v3_rr1.wav
- `BrassSection As4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A%233_v3_rr1.wav
- `BrassSection Cs3.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_D2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_D2_v2_1.wav
- `BrassSection Cs4.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_C3_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_C%233_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_C3_v3_rr1.wav
- `BrassSection Cs5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D4_v3_rr1.wav
- `BrassSection E2.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_D%231_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F1_v2_1.wav
- `BrassSection E3.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_F2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F2_v3_rr1.wav
- `BrassSection E4.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F3_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D%233_v3_rr1.wav
- `BrassSection E5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F4_v3_rr1.wav
- `BrassSection G2.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_G1_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F1_v2_1.wav
- `BrassSection G3.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/F%20Horn/sus/MOHorn_sus_A2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F2_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A2_v3_rr1.wav
- `BrassSection G4.ogg`: mixed from
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F3_v2_1.wav
  - https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_G3_v3_rr1.wav

### Cello (Karoryfer x bigcat Cello), 751 KB

- `Cello A2 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A1_mp_d.wav
- `Cello A2 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A1_f_d.wav
- `Cello A3 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A2_mp_d.wav
- `Cello A3 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A2_f_d.wav
- `Cello A4 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A3_mp_d.wav
- `Cello A4 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/A3_f_d.wav
- `Cello C2 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C1_mp_d.wav
- `Cello C2 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C1_f_d.wav
- `Cello C3 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C2_mp_d.wav
- `Cello C3 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C2_f_d.wav
- `Cello C4 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C3_mp_d.wav
- `Cello C4 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C3_f_d.wav
- `Cello C5 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C4_mp_d.wav
- `Cello C5 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/C4_f_d.wav
- `Cello Ds2 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb1_mp_d.wav
- `Cello Ds2 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb1_f_d.wav
- `Cello Ds3 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb2_mp_d.wav
- `Cello Ds3 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb2_f_d.wav
- `Cello Ds4 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb3_mp_d.wav
- `Cello Ds4 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb3_f_d.wav
- `Cello Ds5 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb4_mp_d.wav
- `Cello Ds5 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Eb4_f_d.wav
- `Cello Fs2 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb1_mp_d.wav
- `Cello Fs2 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb1_f_d.wav
- `Cello Fs3 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb2_mp_d.wav
- `Cello Fs3 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb2_f_d.wav
- `Cello Fs4 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb3_mp_d.wav
- `Cello Fs4 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb3_f_d.wav
- `Cello Fs5 v1.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb4_mp_d.wav
- `Cello Fs5 v2.ogg`: https://github.com/sfzinstruments/karoryfer-bigcat.cello/blob/6fd75fbfc1dbb3109bf26220ba1adea46188a18b/Samples/sus/Gb4_f_d.wav

### Choir Aahs (Karoryfer Hadzi-Fia vowel), 289 KB

- `ChoirAahs A2.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_a3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_bb3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_b3.wav
- `ChoirAahs A3.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_a4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_bb4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_gb4.wav
- `ChoirAahs C2.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_c3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_db3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_d3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_eb3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_e3.wav
- `ChoirAahs C3.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_c4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_b3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_db4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_bb3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_d4.wav
- `ChoirAahs C4.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_bb4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_a4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_gb4.wav
- `ChoirAahs Ds2.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_eb3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_d3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_e3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_db3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_f3.wav
- `ChoirAahs Ds3.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_eb4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_d4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_e4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_db4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_f4.wav
- `ChoirAahs Ds4.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_bb4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_a4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_gb4.wav
- `ChoirAahs Fs2.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_gb3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_f3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_e3.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab3.wav
- `ChoirAahs Fs3.ogg`: mixed from
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_gb4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_f4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_g4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_e4.wav
  - https://github.com/sfzinstruments/legato_vocal_tutorial/blob/fac6461ee4c7f498b23246eced644616fa58d2ec/Samples/vowel_sustain/a/vowel_a_ab4.wav

### Clean Electric Guitar (FreePats Electric Guitar FSBS (clean)), 359 KB

- `CleanGuitar A2 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/A2_s2_soft_01.flac
- `CleanGuitar A2 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/A2_s2_01.flac
- `CleanGuitar B3 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/B3_s5_soft_01.flac
- `CleanGuitar B3 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/B3_s5_01.flac
- `CleanGuitar B4 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/B4_s6_01.flac
- `CleanGuitar C2 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/C2_s1_soft_01.flac
- `CleanGuitar C2 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/C2_s1_01.flac
- `CleanGuitar C3 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/C3_s2_soft_01.flac
- `CleanGuitar C3 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/C3_s2_01.flac
- `CleanGuitar Cs6 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/C%236_s6_01.flac
- `CleanGuitar D5 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/D5_s6_soft_01.flac
- `CleanGuitar D5 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/D5_s6_01.flac
- `CleanGuitar E2 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E2_s1_soft_01.flac
- `CleanGuitar E2 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E2_s1_01.flac
- `CleanGuitar E3 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E3_s3_soft_01.flac
- `CleanGuitar E3 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E3_s3_01.flac
- `CleanGuitar E4 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E4_s6_soft_01.flac
- `CleanGuitar E4 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/E4_s6_01.flac
- `CleanGuitar F5 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/F5_s6_01.flac
- `CleanGuitar G3 v1.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/G3_s4_soft_01.flac
- `CleanGuitar G3 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/G3_s4_01.flac
- `CleanGuitar G4 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/G4_s6_01.flac
- `CleanGuitar Gs5 v2.ogg`: https://github.com/freepats/electric-guitar-FSBS-clean/blob/192cf0d9bf2c4ba6ead8e3524ba3f78818e4fe91/samples/bridge/G%235_s6_01.flac

### Contrabass (VSCO 2 CE), 162 KB

- `Contrabass A2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_A1_v3_rr1.wav
- `Contrabass As1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_A%230_v3_rr1.wav
- `Contrabass B3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_B2_v3_rr1.wav
- `Contrabass Cs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_C%232_v3_rr1.wav
- `Contrabass D2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_D1_v3_rr1.wav
- `Contrabass E3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_E2_v3_rr1.wav
- `Contrabass Fs1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_F%230_v3_rr1.wav
- `Contrabass Fs2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_F%231_v3_rr1.wav
- `Contrabass Gs3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Strings/Solo%20Contrabass/SusVib/BKCtbss_SusVib_G%232_v3_rr1.wav

### Electric Bass (Karoryfer Swagbass), 319 KB

- `ElectricBass A0 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a1_p_rr1.wav
- `ElectricBass A0 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a1_f_rr1.wav
- `ElectricBass A2 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a3_p_rr1.wav
- `ElectricBass A2 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a3_f_rr1.wav
- `ElectricBass A3 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a4_p_rr1.wav
- `ElectricBass A3 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a4_f_rr1.wav
- `ElectricBass A4 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a5_p_rr1.wav
- `ElectricBass A4 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/a5_f_rr1.wav
- `ElectricBass C1 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c2_p_rr1.wav
- `ElectricBass C1 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c2_f_rr1.wav
- `ElectricBass C2 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c3_p_rr1.wav
- `ElectricBass C2 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c3_f_rr1.wav
- `ElectricBass C3 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c4_p_rr1.wav
- `ElectricBass C3 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c4_f_rr1.wav
- `ElectricBass C4 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c5_p_rr1.wav
- `ElectricBass C4 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/c5_f_rr1.wav
- `ElectricBass G1 v1.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/g2_p_rr1.wav
- `ElectricBass G1 v2.ogg`: https://github.com/sfzinstruments/karoryfer.swagbass/blob/9d10fcae71af1975988ddecd5af1c95d372c7355/notes/g2_f_rr1.wav

### Electric Piano (VCSL), 725 KB

- `ElectricPiano C2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C2_vl2.wav
- `ElectricPiano C2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C2_vl3.wav
- `ElectricPiano C3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C3_vl2.wav
- `ElectricPiano C3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C3_vl3.wav
- `ElectricPiano C4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C4_vl2.wav
- `ElectricPiano C4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C4_vl3.wav
- `ElectricPiano C5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C5_vl2.wav
- `ElectricPiano C5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C5_vl3.wav
- `ElectricPiano C6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C6_vl2.wav
- `ElectricPiano C6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C6_vl3.wav
- `ElectricPiano C7 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C7_vl2.wav
- `ElectricPiano C7 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_C7_vl3.wav
- `ElectricPiano E1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E1_vl2.wav
- `ElectricPiano E1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E1_vl3.wav
- `ElectricPiano E2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E2_vl2.wav
- `ElectricPiano E2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E2_vl3.wav
- `ElectricPiano E3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E3_vl2.wav
- `ElectricPiano E3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E3_vl3.wav
- `ElectricPiano E4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E4_vl2.wav
- `ElectricPiano E4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E4_vl3.wav
- `ElectricPiano E5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E5_vl2.wav
- `ElectricPiano E5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E5_vl3.wav
- `ElectricPiano E6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E6_vl2.wav
- `ElectricPiano E6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_E6_vl3.wav
- `ElectricPiano Gs1 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%231_vl2.wav
- `ElectricPiano Gs1 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%231_vl3.wav
- `ElectricPiano Gs2 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%232_vl2.wav
- `ElectricPiano Gs2 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%232_vl3.wav
- `ElectricPiano Gs3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%233_vl2.wav
- `ElectricPiano Gs3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%233_vl3.wav
- `ElectricPiano Gs4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%234_vl2.wav
- `ElectricPiano Gs4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%234_vl3.wav
- `ElectricPiano Gs5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%235_vl2.wav
- `ElectricPiano Gs5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%235_vl3.wav
- `ElectricPiano Gs6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%236_vl2.wav
- `ElectricPiano Gs6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Electrophones/TX81Z/FM%20Piano/FMPiano_G%236_vl3.wav

### Epic Percussion (VCSL + VSCO 2 CE), 289 KB

- `clap.ogg`: (the Drum Kit's clap.ogg)
- `closedHat.ogg`: (the Drum Kit's closedHat.ogg)
- `crash 1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Clash%20Cymbals%201/cymbal_crash1_ff2.wav
- `crash 2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Clash%20Cymbals%201/cymbal_crash1_ff3.wav
- `highTom 1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani5_Hit_v3_rr1_Sum.wav
- `highTom 2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani5_Hit_v3_rr2_Sum.wav
- `kick v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Bass%20Drum%202/bassdrum_hit_f.wav
- `kick v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Bass%20Drum%202/bassdrum_hit_ff.wav
- `lowTom 1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani1_Hit_v3_rr1_Sum.wav
- `lowTom 2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani1_Hit_v3_rr2_Sum.wav
- `midTom 1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani3_Hit_v3_rr1_Sum.wav
- `midTom 2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Percussion/Timpani/Timpani3_Hit_v3_rr2_Sum.wav
- `openHat.ogg`: (the Drum Kit's openHat.ogg)
- `pedalHat.ogg`: (the Drum Kit's pedalHat.ogg)
- `ride.ogg`: (the Drum Kit's ride.ogg)
- `rim.ogg`: (the Drum Kit's rim.ogg)
- `snare 1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Snare%20Drum%2C%20Modern%201/Snare2_HitSN_v6_rr1_Mid.wav
- `snare 2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Membranophones/Struck%20Membranophones/Snare%20Drum%2C%20Modern%201/Snare2_HitSN_v6_rr2_Mid.wav

### Hand Percussion (FreePats World Percussion + VCSL), 191 KB

- `clap 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/HandClap/01_02.flac
- `clap 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/HandClap/01_03.flac
- `closedHat 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/EggShaker/fast_01.flac
- `closedHat 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/EggShaker/fast_02.flac
- `closedHat 3.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/EggShaker/fast_03.flac
- `crash 1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tambourine%201/Tamb1_Shake_rr1_Mid.wav
- `crash 2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tambourine%201/Tamb1_Shake_rr2_Mid.wav
- `highTom 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Bongos/1_01.flac
- `highTom 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Bongos/1_02.flac
- `highTom 3.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Bongos/1_06.flac
- `kick 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/LowConga/v3_01_01.flac
- `kick 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/LowConga/v3_01_02.flac
- `lowTom 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Conga/v3_01_01.flac
- `lowTom 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Conga/v3_01_02.flac
- `midTom 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/HighConga/v3_01_01.flac
- `midTom 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/HighConga/v3_01_02.flac
- `openHat 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Tambourine/01_01.flac
- `openHat 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Tambourine/02_01.flac
- `pedalHat 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Maracas/01_01.flac
- `pedalHat 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Maracas/02_01.flac
- `ride 1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Cowbells/Cowbell1_Hit_v3_rr1_Mid.wav
- `ride 2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Cowbells/Cowbell1_Hit_v4_rr1_Mid.wav
- `rim 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Claves/01.flac
- `rim 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/Claves/02.flac
- `snare 1.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/MutedConga/v2_02_01.flac
- `snare 2.ogg`: https://github.com/freepats/world-percussion/blob/e54eb2912a0d6d4444ab205d52f778e27da0fc96/samples/MutedConga/v2_02_02.flac

### Harmonica (VCSL), 145 KB

- `Harmonica C4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_C3.wav
- `Harmonica C5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_C4.wav
- `Harmonica C6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_C5.wav
- `Harmonica C7.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_C6.wav
- `Harmonica E4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_E3.wav
- `Harmonica E5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_E4.wav
- `Harmonica E6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_E5.wav
- `Harmonica G5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_G4.wav
- `Harmonica G6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Free%20Aerophones/Harmonica-Hohner-Special20-C/Sustains/Normal/Hohner-Special20_Normal_G5.wav

### Harpsichord (VCSL), 277 KB

- `Harpsichord As1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_A%230_rr1.wav
- `Harpsichord As2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_A%231_rr1.wav
- `Harpsichord As3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_A%232_rr1.wav
- `Harpsichord As4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_A%233_rr1.wav
- `Harpsichord As5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_A%234_rr1.wav
- `Harpsichord D2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_D1_rr1.wav
- `Harpsichord D3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_D2_rr1.wav
- `Harpsichord D4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_D3_rr1.wav
- `Harpsichord D5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_D4_rr1.wav
- `Harpsichord D6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_D5_rr1.wav
- `Harpsichord Fs2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_F%231_rr1.wav
- `Harpsichord Fs3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_F%232_rr1.wav
- `Harpsichord Fs4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_F%233_rr1.wav
- `Harpsichord Fs5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Chordophones/Zithers/Harpsichord%2C%20English/Sustains/Normal/ZuckermannKitHarpsi_Normal_Sus_F%234_rr1.wav

### Kalimba (VCSL), 131 KB

- `Kalimba A5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_A4_k1_vl3_rr2.wav
- `Kalimba B3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_B2_k8_vl3_rr2.wav
- `Kalimba B4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_B3_k12_vl3_rr2.wav
- `Kalimba Ds4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_D%233_k6_vl3_rr2.wav
- `Kalimba Ds5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_D%234_k13_vl3_rr2.wav
- `Kalimba Fs4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_F%233_k10_vl3_rr2.wav
- `Kalimba Fs5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Plucked%20Idiophones/Kalimba%2C%20Kenya/Mbira6_Normal_MainSpirit_F%234_k14_vl3_rr2.wav

### Nylon Guitar (FreePats Spanish Classical Guitar), 246 KB

- `NylonGuitar A4.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/A4.flac
- `NylonGuitar A5.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/A5.flac
- `NylonGuitar As1.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/A%231.flac
- `NylonGuitar B2.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/B2.flac
- `NylonGuitar B3.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/B3.flac
- `NylonGuitar C5.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/C5.flac
- `NylonGuitar C6.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/C6.flac
- `NylonGuitar Cs2.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/C%232.flac
- `NylonGuitar D3.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/D3.flac
- `NylonGuitar D4.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/D4.flac
- `NylonGuitar Ds5.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/D%235.flac
- `NylonGuitar E2.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/E2.flac
- `NylonGuitar F3.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/F3.flac
- `NylonGuitar F4.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/F4.flac
- `NylonGuitar Fs5.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/F%235.flac
- `NylonGuitar G1.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/G1.flac
- `NylonGuitar G2.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/G2.flac
- `NylonGuitar Gs3.ogg`: https://github.com/freepats/spanish-classical-guitar/blob/6f4eb1b092acc88f5448cea1a0001bd07b971af8/samples/G%233.flac

### Oboe (VSCO 2 CE), 148 KB

- `Oboe As3.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_A%232_v3_Main.wav
- `Oboe As4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_A%233_v3_Main.wav
- `Oboe As5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_A%234_v3_Main.wav
- `Oboe D4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_D3_v3_Main.wav
- `Oboe D5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_D4_v3_Main.wav
- `Oboe D6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_D5_v3_Main.wav
- `Oboe F4.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_F3_v3_Main.wav
- `Oboe F5.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_F4_v3_Main.wav
- `Oboe F6.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Woodwinds/Oboe/Sus/Oboe_Sus_F5_v3_Main.wav

### Overdrive Guitar (FreePats Electric Guitar FSBS (dist1)), 326 KB

- `OverdriveGuitar A2.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/A2_s2_01.flac
- `OverdriveGuitar B3.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/B3_s5_01.flac
- `OverdriveGuitar B4.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/B4_s6_01.flac
- `OverdriveGuitar C2.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/C2_s1_01.flac
- `OverdriveGuitar C3.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/C3_s2_01.flac
- `OverdriveGuitar Cs6.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/C%236_s6_01.flac
- `OverdriveGuitar D5.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/D5_s6_01.flac
- `OverdriveGuitar E2.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/E2_s1_01.flac
- `OverdriveGuitar E3.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/E3_s3_01.flac
- `OverdriveGuitar E4.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/E4_s6_01.flac
- `OverdriveGuitar F5.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/F5_s6_01.flac
- `OverdriveGuitar G3.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/G3_s4_01.flac
- `OverdriveGuitar G4.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/G4_s6_01.flac
- `OverdriveGuitar Gs5.ogg`: https://github.com/freepats/electric-guitar-FSBS-dist1/blob/bbae17f0ad16f5edd7ec22178d181f3e3f6696fa/samples/bridge/G%235_s6_01.flac

### Recorder (VCSL), 115 KB

- `Recorder C5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_C4_rr1_Main.wav
- `Recorder C6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_C5_rr1_Main.wav
- `Recorder E5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_E4_rr1_Main.wav
- `Recorder E6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_E5_rr1_Main.wav
- `Recorder F4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_F3_rr1_Main.wav
- `Recorder Gs4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_G%233_rr1_Main.wav
- `Recorder Gs5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Edge-blown%20Aerophones/Baroque%20Alto%20Recorder/Sustain/AltRecorder_Sus_G%234_rr1_Main.wav

### Rock Kit (Virtuosity Drums), 399 KB

- `clap.ogg`: (the Drum Kit's clap.ogg)
- `closedHat v1 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl2_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl2_rr1.flac
- `closedHat v1 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl2_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl2_rr2.flac
- `closedHat v1 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl2_rr3.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl2_rr3.flac
- `closedHat v2 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl4_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl4_rr1.flac
- `closedHat v2 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl4_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl4_rr2.flac
- `closedHat v2 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_closed_vl4_rr3.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_closed_vl4_rr3.flac
- `crash 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/crash/oh_crash_crash_vl3_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/crash/room_crash_crash_vl3_rr1.flac
- `crash 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/crash/oh_crash_crash_vl3_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/crash/room_crash_crash_vl3_rr2.flac
- `highTom 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/htom/mid_htom_center_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/htom/oh_htom_center_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/htom/room_htom_center_vl14.flac
- `highTom 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/htom/mid_htom_center_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/htom/oh_htom_center_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/htom/room_htom_center_vl16.flac
- `kick v1 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl3_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl3_rr1.flac
- `kick v1 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl3_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl3_rr2.flac
- `kick v1 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl3_rr3.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl3_rr3.flac
- `kick v2 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl4_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl4_rr1.flac
- `kick v2 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl4_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl4_rr2.flac
- `kick v2 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/kickmic/kick/kickmic_kick_snoff_vl4_rr3.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/kick/room_kick_snoff_vl4_rr3.flac
- `lowTom 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/ltom/mid_ltom_center_vl12.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/ltom/oh_ltom_center_vl12.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/ltom/room_ltom_center_vl12.flac
- `lowTom 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/ltom/mid_ltom_center_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/ltom/oh_ltom_center_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/ltom/room_ltom_center_vl14.flac
- `midTom 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/htom/mid_htom_center_vl11.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/htom/oh_htom_center_vl11.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/htom/room_htom_center_vl11.flac
- `midTom 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/htom/mid_htom_center_vl13.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/htom/oh_htom_center_vl13.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/htom/room_htom_center_vl13.flac
- `openHat 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_open_vl3_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_open_vl3_rr1.flac
- `openHat 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_open_vl3_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_open_vl3_rr2.flac
- `pedalHat 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_pedal_vl3_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_pedal_vl3_rr1.flac
- `pedalHat 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/hh/oh_hh_pedal_vl3_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/mid/hh/mid_hh_pedal_vl3_rr2.flac
- `ride 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/ride/oh_ride_ride_vl2_rr1.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/ride/room_ride_ride_vl2_rr1.flac
- `ride 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/ride/oh_ride_ride_vl2_rr2.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/ride/room_ride_ride_vl2_rr2.flac
- `ride 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/ride/oh_ride_ride_vl2_rr3.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/ride/room_ride_ride_vl2_rr3.flac
- `rim 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_crossstick_vl12.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_crossstick_vl12.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_crossstick_vl12.flac
- `rim 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_crossstick_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_crossstick_vl14.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_crossstick_vl14.flac
- `rim 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_crossstick_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_crossstick_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_crossstick_vl16.flac
- `snare v1 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl16.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl16.flac
- `snare v1 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl18.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl18.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl18.flac
- `snare v1 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl20.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl20.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl20.flac
- `snare v2 1.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl32.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl32.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl32.flac
- `snare v2 2.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl34.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl34.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl34.flac
- `snare v2 3.ogg`: mixed from
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/snaremic/snare/snaremic_snare_center_vl36.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/oh/snare/oh_snare_center_vl36.flac
  - https://github.com/sfzinstruments/virtuosity_drums/blob/9f04cf9a734527edfbb0a4eee1f674e45bbf71bc/Samples/room/snare/room_snare_center_vl36.flac

### Steel Drum (jSteelDrum), 97 KB

- `SteelDrum A4.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_069__A4_4.flac
- `SteelDrum A5.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_081__A5_4.flac
- `SteelDrum C4.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_060__C4_4.flac
- `SteelDrum C5.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_072__C5_4.flac
- `SteelDrum Ds4.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_063_Eb4_4.flac
- `SteelDrum Ds5.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_075_Eb5_4.flac
- `SteelDrum Fs4.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_066_Gb4_4.flac
- `SteelDrum Fs5.ogg`: https://github.com/sfzinstruments/jlearman.SteelDrum/blob/dc15a36ad69a43b0d240fcbd0cc78fbc61b2b47e/flac/SteelDrum_078_Gb5_4.flac

### Tenor Sax (VCSL), 184 KB

- `TenorSax As2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_A%231_var2.wav
- `TenorSax As3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_A%232_var4.wav
- `TenorSax As4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_A%233_var3.wav
- `TenorSax As5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_A%234_var2.wav
- `TenorSax D3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_D2_var2.wav
- `TenorSax D4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_D3_var1.wav
- `TenorSax D5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_D4_var1.wav
- `TenorSax Fs3.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_F%232_var3.wav
- `TenorSax Fs4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_F%233_var2.wav
- `TenorSax G5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Aerophones/Reed%20Aerophones/Tenor%20Saxophone/Vibrato/BrettTenor_Vib_Main_G4_var3.wav

### Trombone (VSCO 2 CE), 253 KB

- `Trombone As1 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_A%230_v1_1.wav
- `Trombone As2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_A%231_v1_1.wav
- `Trombone As2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_A%231_v3_1.wav
- `Trombone C4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_C3_v1_1.wav
- `Trombone C4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_C3_v3_1.wav
- `Trombone Cs2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_C%231_v1_1.wav
- `Trombone D3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_D2_v1_1.wav
- `Trombone D3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_D2_v3_1.wav
- `Trombone Ds4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_D%233_v1_1.wav
- `Trombone Ds4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_D%233_v3_1.wav
- `Trombone F2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F1_v1_1.wav
- `Trombone F2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F1_v3_1.wav
- `Trombone F3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F2_v1_1.wav
- `Trombone F3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tenor%20Trombone/sus/tenortbn_sus_F2_v3_1.wav

### Trumpet (VSCO 2 CE), 346 KB

- `Trumpet A3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A2_v1_rr1.wav
- `Trumpet A3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A2_v3_rr1.wav
- `Trumpet A5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A4_v1_rr1.wav
- `Trumpet A5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A4_v3_rr1.wav
- `Trumpet As4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A%233_v1_rr1.wav
- `Trumpet As4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_A%233_v3_rr1.wav
- `Trumpet C4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_C3_v1_rr1.wav
- `Trumpet C4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_C3_v3_rr1.wav
- `Trumpet C6 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_C5_v1_rr1.wav
- `Trumpet C6 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_C5_v3_rr1.wav
- `Trumpet D5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D4_v1_rr1.wav
- `Trumpet D5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D4_v3_rr1.wav
- `Trumpet Ds4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D%233_v1_rr1.wav
- `Trumpet Ds4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_D%233_v3_rr1.wav
- `Trumpet F3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F2_v1_rr1.wav
- `Trumpet F3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F2_v3_rr1.wav
- `Trumpet F5 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F4_v1_rr1.wav
- `Trumpet F5 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_F4_v3_rr1.wav
- `Trumpet G4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_G3_v1_rr1.wav
- `Trumpet G4 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Trumpet/sus/Sum_SHTrumpet_sus_G3_v3_rr1.wav

### Tuba (VSCO 2 CE), 168 KB

- `Tuba As1 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%230_v1_rr1_Mid.wav
- `Tuba As1 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%230_v3_rr1_Mid.wav
- `Tuba As2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%231_v1_rr1_Mid.wav
- `Tuba As2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%231_v3_rr1_Mid.wav
- `Tuba As3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%232_v1_rr1_Mid.wav
- `Tuba As3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_A%232_v3_rr1_Mid.wav
- `Tuba D3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_D2_v1_rr1_Mid.wav
- `Tuba D3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_D2_v3_rr1_Mid.wav
- `Tuba D4 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_D3_v1_rr1_Mid.wav
- `Tuba Ds2 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_D%231_v1_rr1_Mid.wav
- `Tuba Ds2 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_D%231_v3_rr1_Mid.wav
- `Tuba F3 v1.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_F2_v1_rr1_Mid.wav
- `Tuba F3 v2.ogg`: https://github.com/sgossner/VSCO-2-CE/blob/440300901dfe9275fd84e0b7763af1f8443ae62e/Brass/Tuba/sus/Tuba3_sus_F2_v3_rr1_Mid.wav

### Tubular Bells (VCSL), 173 KB

- `TubularBells B5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_B4_v4_1.wav
- `TubularBells C5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_C4_v4_1.wav
- `TubularBells D6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_D5_v4_1.wav
- `TubularBells E5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_E4_v4_1.wav
- `TubularBells F6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_F5_v4_1.wav
- `TubularBells G5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Tubular%20Bells%202/TB_hit_G4_v4_1.wav

### Ukulele (FreePats Ukulele), 119 KB

- `Ukulele B4.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/B4.flac
- `Ukulele C4.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/C4.flac
- `Ukulele C6.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/C6.flac
- `Ukulele Ds5.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/D%235.flac
- `Ukulele E4.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/E4.flac
- `Ukulele G4.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/G4.flac
- `Ukulele G5.ogg`: https://github.com/freepats/ukulele1/blob/86d345f6f7b79a106ace98eca0da19b087786dba/samples/G5.flac

### Vibraphone (VCSL), 390 KB

- `Vibraphone A3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_A2_v1_rr1_Main.wav
- `Vibraphone A3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_A2_v2_rr1_Main.wav
- `Vibraphone A5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_A4_v1_rr1_Main.wav
- `Vibraphone A5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_A4_v2_rr1_Main.wav
- `Vibraphone B4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_B3_v1_rr1_Main.wav
- `Vibraphone B4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_B3_v2_rr1_Main.wav
- `Vibraphone C4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_C3_v1_rr2_Main.wav
- `Vibraphone C4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_C3_v2_rr1_Main.wav
- `Vibraphone C6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_C5_v1_rr1_Main.wav
- `Vibraphone C6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_C5_v2_rr1_Main.wav
- `Vibraphone D5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_D4_v1_rr1_Main.wav
- `Vibraphone D5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_D4_v2_rr1_Main.wav
- `Vibraphone E4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_E3_v1_rr2_Main.wav
- `Vibraphone E4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_E3_v2_rr1_Main.wav
- `Vibraphone E6 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_E5_v1_rr1_Main.wav
- `Vibraphone E6 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_E5_v2_rr1_Main.wav
- `Vibraphone F3 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_F2_v1_rr1_Main.wav
- `Vibraphone F3 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_F2_v2_rr1_Main.wav
- `Vibraphone F5 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_F4_v1_rr1_Main.wav
- `Vibraphone F5 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_F4_v2_rr1_Main.wav
- `Vibraphone G4 v1.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_G3_v1_rr1_Main.wav
- `Vibraphone G4 v2.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Vibraphone/Soft%20Mallets/Vibes_soft_G3_v2_rr1_Main.wav

### Xylophone (VCSL), 59 KB

- `Xylophone C5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_C4_ff_01_far.wav
- `Xylophone C6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_C5_ff_01_far.wav
- `Xylophone C7.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_C6_ff_01_far.wav
- `Xylophone C8.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_C7_ff_01_far.wav
- `Xylophone G4.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_G3_ff_01_far.wav
- `Xylophone G5.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_G4_ff_01_far.wav
- `Xylophone G6.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_G5_ff_01_far.wav
- `Xylophone G7.ogg`: https://github.com/sgossner/VCSL/blob/c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e/Idiophones/Struck%20Idiophones/Xylophone/Medium%20Mallets/Xylo_Medium_G6_ff_01_far.wav

