#!/usr/bin/env bash
# Rebuilds every file under assets/audio/ from its CC0 source. Run by hand, not by CI:
#   tools/audio/build.sh [work_dir]
# Needs curl, unzip, bsdtar (for .7z) and ffmpeg. Sources and licences: assets/CREDITS.md.
# Downloads land in a fresh work dir (default: a new temp dir), never in the repo.
set -euo pipefail
cd "$(dirname "$0")/../.."
OUT=assets/audio
WORK=${1:-$(mktemp -d)}
DL=$WORK/dl
X=$WORK/x
mkdir -p "$DL" "$X" "$OUT"/{amb,step,world,voice,scare}
UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36"
OGA=https://opengameart.org/sites/default/files

# fetch <url>: download once into $DL, keeping the URL's file name.
fetch() {
	local f
	f=$DL/$(basename "$1")
	[ -s "$f" ] || curl -sfL -A "$UA" -o "$f" "$1"
}

# unpack <archive> <name>: extract into $X/<name>.
unpack() {
	mkdir -p "$X/$2"
	case $1 in
	*.zip) unzip -qo "$1" -d "$X/$2" ;;
	*) bsdtar -xf "$1" -C "$X/$2" ;;
	esac
}

# kenney <slug>: a kenney.nl pack. Its download link is signed per visit.
kenney() {
	local id url jar=$DL/kenney.cookies
	[ -s "$DL/kenney_$1.zip" ] && return
	id=$(printf 'assets/%s' "$1" | xxd -p | tr -d '\n')
	curl -sfL -c "$jar" -b "$jar" -A "$UA" "https://kenney.nl/assets/$1" -o /dev/null
	url=$(curl -sfL -c "$jar" -b "$jar" -A "$UA" -H "Referer: https://kenney.nl/assets/$1" \
		"https://kenney.nl/download-link/$id" | sed -E 's/.*"url":"([^"]+)".*/\1/; s#\\/#/#g')
	curl -sfL -b "$jar" -A "$UA" -o "$DL/kenney_$1.zip" "$url"
}

# peak <in> <out> <peak_db>: normalise the peak to peak_db.
peak() {
	local max
	max=$(ffmpeg -hide_banner -nostats -i "$1" -af volumedetect -f null - 2>&1 |
		sed -nE 's/.*max_volume: (-?[0-9.]+) dB.*/\1/p')
	ffmpeg -hide_banner -loglevel error -y -i "$1" -af "volume=$(echo "$3 - $max" | bc)dB" "$2"
}

# shot <in> <out.wav> [filter] [peak_db]: a mono 44.1 kHz 16-bit one-shot.
shot() {
	local tmp=$WORK/tmp.wav
	ffmpeg -hide_banner -loglevel error -y -i "$1" -af "${3:-anull}" -ac 1 -ar 44100 "$tmp"
	peak "$tmp" "$2" "${4:--1}"
}

# loop <in> <out.ogg> [filter] [peak_db]: an OGG Vorbis loop (dual mono: the native encoder needs two channels).
loop() {
	local tmp=$WORK/tmp.wav
	ffmpeg -hide_banner -loglevel error -y -i "$1" -af "${3:-anull}" -ac 1 -ar 44100 "$tmp"
	peak "$tmp" "$WORK/tmp2.wav" "${4:--3}"
	ffmpeg -hide_banner -loglevel error -y -i "$WORK/tmp2.wav" -ac 2 -c:a vorbis -strict -2 -q:a 5 "$2"
}

# ---- downloads ----
kenney impact-sounds
fetch "$OGA/RPGsounds_Kenney.zip"
fetch "$OGA/Fantozzi-footsteps.7z"
fetch "$OGA/crickets-oneloop.mp3"
fetch "$OGA/windy_ambiance.ogg"
fetch "$OGA/amb_fridge_loop_1.wav"
fetch "$OGA/wind%20background%20noise%202.wav"
fetch "$OGA/scrapes.zip"
fetch "$OGA/qubodupSqueakyRat.7z"
fetch "$OGA/mouse-2.wav"
fetch "$OGA/100-CC0-wood-metal-SFX.zip"
fetch "$OGA/MoreSounds.zip"
fetch "$OGA/adding_salt_01.ogg"
fetch "$OGA/steam_hisses.zip"
fetch "$OGA/flame.ogg"
fetch "$OGA/ignition.flac"
fetch "$OGA/iron_door.ogg"
fetch "$OGA/creaky_door_hinge.wav"
fetch "$OGA/horrorbreathing.zip"
fetch "$OGA/ghostbreath.flac"
fetch "$OGA/sounds-of-madness-ogg.zip"
fetch "$OGA/scream_horror1.mp3"
fetch "$OGA/jumpscare.wav"
fetch "$OGA/horror_hit_soundpack_1.zip"

unpack "$DL/kenney_impact-sounds.zip" impact
unpack "$DL/RPGsounds_Kenney.zip" rpg
unpack "$DL/Fantozzi-footsteps.7z" fantozzi
unpack "$DL/scrapes.zip" scrapes
unpack "$DL/qubodupSqueakyRat.7z" rat
unpack "$DL/100-CC0-wood-metal-SFX.zip" woodmetal
unpack "$DL/MoreSounds.zip" more
unpack "$DL/steam_hisses.zip" steam
unpack "$DL/horrorbreathing.zip" breathing
unpack "$DL/sounds-of-madness-ogg.zip" madness
unpack "$DL/horror_hit_soundpack_1.zip" hits

# find_one <dir> <name>: the one file called <name> under $X/<dir>.
find_one() { find "$X/$1" -type f -name "$2" | head -1; }

# ---- ambience loops ----
# Insects: the one-loop cut is already seamless.
loop "$DL/crickets-oneloop.mp3" "$OUT/amb/insects.ogg"
# Wind: 60 s of the long take, faded at both ends so the loop seam is soft.
loop "$DL/windy_ambiance.ogg" "$OUT/amb/wind.ogg" \
	"atrim=20:80,afade=t=in:d=2,afade=t=out:st=58:d=2"
loop "$DL/amb_fridge_loop_1.wav" "$OUT/amb/fridge.ogg"
# Room tone: outside air as heard through closed walls.
loop "$DL/wind%20background%20noise%202.wav" "$OUT/amb/room.ogg" \
	"atrim=0:40,lowpass=f=250,lowpass=f=250,afade=t=in:d=2,afade=t=out:st=38:d=2" -12

# ---- footsteps: Kenney Impact Sounds, tile from Fantozzi's stone steps ----
for s in carpet wood concrete grass; do
	for i in 0 1 2 3; do
		shot "$X/impact/Audio/footstep_${s}_00$i.ogg" "$OUT/step/${s}_$((i + 1)).wav" anull -6
	done
done
i=1
for f in StoneL1 StoneR1 StoneL2 StoneR2; do
	# Hard soles on stone, brightened and given a short tiled-room slap.
	shot "$(find_one fantozzi "Fantozzi-$f.flac")" "$OUT/step/tile_$i.wav" \
		"highpass=f=250,aecho=0.8:0.4:23:0.25" -6
	i=$((i + 1))
done

# ---- house noises ----
# Possums in the roof: scurrying and chitters through the ceiling.
shot "$X/scrapes/scrape-4.wav" "$OUT/world/possum_1.wav" "lowpass=f=1800,asetrate=44100*0.8,aresample=44100" -4
shot "$(find_one rat qubodupSqueakyRatAttack.flac)" "$OUT/world/possum_2.wav" \
	"asetrate=44100*0.6,aresample=44100,lowpass=f=2500,apad=pad_dur=0.3" -4
shot "$DL/mouse-2.wav" "$OUT/world/possum_3.wav" "asetrate=44100*0.55,aresample=44100,lowpass=f=2500" -4
# Creaks: Kenney's creaks, pitched down to sound like a house settling.
for i in 1 2 3; do
	shot "$(find_one rpg "creak$i.ogg")" "$OUT/world/creak_$i.wav" "asetrate=44100*0.8,aresample=44100" -3
done
# Knocks: Kenney wood impacts laid out as knuckle raps.
k() { find_one impact "impactWood_medium_00$1.ogg"; }
ffmpeg -hide_banner -loglevel error -y -i "$(k 0)" -i "$(k 1)" -i "$(k 2)" -filter_complex \
	"[1]adelay=330|330[b];[2]adelay=640|640[c];[0][b][c]amix=inputs=3:normalize=0,lowpass=f=3000" "$WORK/knock.wav"
shot "$WORK/knock.wav" "$OUT/world/knock_1.wav" anull -2
ffmpeg -hide_banner -loglevel error -y -i "$(k 3)" -i "$(k 4)" -filter_complex \
	"[1]adelay=210|210[b];[0][b]amix=inputs=2:normalize=0,lowpass=f=3000" "$WORK/knock.wav"
shot "$WORK/knock.wav" "$OUT/world/knock_2.wav" anull -2
ffmpeg -hide_banner -loglevel error -y -i "$(k 0)" -i "$(k 2)" -i "$(k 4)" -i "$(k 1)" -filter_complex \
	"[1]adelay=900|900[b];[2]adelay=1150|1150[c];[3]adelay=1900|1900[d];[0][b][c][d]amix=inputs=4:normalize=0,lowpass=f=2200" "$WORK/knock.wav"
shot "$WORK/knock.wav" "$OUT/world/knock_3.wav" anull -2

# ---- one-shots ----
shot "$X/woodmetal/wood_close_01.ogg" "$OUT/world/cabinet_shut.wav"
shot "$(find_one more Velcro_01.wav)" "$OUT/world/tape.wav" "asetrate=44100*0.85,aresample=44100"
shot "$DL/adding_salt_01.ogg" "$OUT/world/salt_pour.wav"
ffmpeg -hide_banner -loglevel error -y -i "$(find_one steam 'steam hisses - Marker #1.wav')" -i "$DL/flame.ogg" \
	-filter_complex "[0]aresample=44100,aformat=channel_layouts=mono[a];[1]aresample=44100,aformat=channel_layouts=mono[b];[a][b]amix=inputs=2:normalize=0" "$WORK/burn.wav"
shot "$WORK/burn.wav" "$OUT/world/salt_burn.wav"
shot "$(find_one more Camera_01.wav)" "$OUT/world/shutter.wav"
shot "$DL/ignition.flac" "$OUT/world/match.wav" "atrim=0:1,afade=t=out:st=0.8:d=0.2"
shot "$DL/iron_door.ogg" "$OUT/world/hatch.wav" "asetrate=44100*1.15,aresample=44100"
shot "$DL/creaky_door_hinge.wav" "$OUT/world/door.wav"
shot "$(find_one rpg cloth1.ogg)" "$OUT/world/cloth.wav"
# A body hitting the floor: a heavy soft impact and a wood impact, an octave down.
ffmpeg -hide_banner -loglevel error -y -i "$(find_one impact impactSoft_heavy_000.ogg)" \
	-i "$(find_one impact impactWood_heavy_000.ogg)" -filter_complex \
	"[0][1]amix=inputs=2:normalize=0,asetrate=44100*0.5,aresample=44100" "$WORK/thud.wav"
shot "$WORK/thud.wav" "$OUT/world/thud.wav"

# ---- voices ----
shot "$(find_one breathing horrorbreathing.wav)" "$OUT/voice/breath_1.wav" anull -3
shot "$DL/ghostbreath.flac" "$OUT/voice/breath_2.wav" "asetrate=44100*0.85,aresample=44100" -3
# Whispers: a menacing low reading, reversed, thinned and given a ghostly echo.
m=$(find_one madness a3-menacing.ogg)
shot "$m" "$OUT/voice/whisper_1.wav" "atrim=0:4.6,areverse,highpass=f=400,aecho=0.8:0.6:120:0.35" -4
shot "$m" "$OUT/voice/whisper_2.wav" "atrim=8.45:12.2,areverse,highpass=f=400,aecho=0.8:0.6:120:0.35" -4
# The possession scream, and its pitched-down distorted twin played with it.
shot "$DL/scream_horror1.mp3" "$OUT/voice/scream.wav" "atrim=0.25:10.8,afade=t=in:d=0.05,afade=t=out:st=10.4:d=0.15" -1
shot "$DL/scream_horror1.mp3" "$OUT/voice/scream_low.wav" \
	"atrim=0.25:6.58,afade=t=in:d=0.03,afade=t=out:st=6.24:d=0.09,asetrate=44100*0.6,aresample=44100,acrusher=bits=6:mix=0.35,aeval=tanh(3*val(0)):c=same,lowpass=f=4000" -4

# ---- stingers ----
h() { find_one hits "$1.wav"; }
shot "$DL/jumpscare.wav" "$OUT/scare/stinger_hit_1.wav" anull -0.5
ffmpeg -hide_banner -loglevel error -y -i "$(h 'Very Bassy 1')" -i "$(h 'High 3')" -filter_complex \
	"[0][1]amix=inputs=2:normalize=0" "$WORK/hit.wav"
shot "$WORK/hit.wav" "$OUT/scare/stinger_hit_2.wav" anull -0.5
# Riser: a bass hit's echo tail played backwards, so it swells into the scare.
shot "$(h 'Very Bassy 2')" "$OUT/scare/stinger_rise.wav" \
	"apad=pad_dur=1,aecho=0.8:0.7:300|700:0.5|0.35,atrim=0:4,areverse" -1

echo "Built $(find "$OUT" -name '*.wav' -o -name '*.ogg' | wc -l | tr -d ' ') files in $OUT ($(du -sh "$OUT" | cut -f1))."
