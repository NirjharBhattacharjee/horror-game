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

# verify <file> <sha256>: stop if a download is not the file the credits describe.
verify() {
	echo "$2  $1" | shasum -a 256 -c --status || {
		echo "sha256 mismatch: $1" >&2
		exit 1
	}
}

# fetch <url> <sha256>: download once into $DL, keeping the URL's file name.
fetch() {
	local f
	f=$DL/$(basename "$1")
	[ -s "$f" ] || curl -sfL -A "$UA" -o "$f" "$1"
	verify "$f" "$2"
}

# unpack <archive> <name>: extract into $X/<name>.
unpack() {
	mkdir -p "$X/$2"
	case $1 in
	*.zip) unzip -qo "$1" -d "$X/$2" ;;
	*) bsdtar -xf "$1" -C "$X/$2" ;;
	esac
}

# kenney <slug> <sha256>: a kenney.nl pack. Its download link is signed per visit.
kenney() {
	local id url jar=$DL/kenney.cookies
	[ -s "$DL/kenney_$1.zip" ] && verify "$DL/kenney_$1.zip" "$2" && return
	id=$(printf 'assets/%s' "$1" | xxd -p | tr -d '\n')
	curl -sfL -c "$jar" -b "$jar" -A "$UA" "https://kenney.nl/assets/$1" -o /dev/null
	url=$(curl -sfL -c "$jar" -b "$jar" -A "$UA" -H "Referer: https://kenney.nl/assets/$1" \
		"https://kenney.nl/download-link/$id" | sed -E 's/.*"url":"([^"]+)".*/\1/; s#\\/#/#g')
	curl -sfL -b "$jar" -A "$UA" -o "$DL/kenney_$1.zip" "$url"
	verify "$DL/kenney_$1.zip" "$2"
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
kenney impact-sounds \
	029d734af1582474edf3a694d1b0cebc97c1c152f2f39fa34d4c2bafc5de77f8
fetch "$OGA/RPGsounds_Kenney.zip" \
	3ae398ad63e293f9c450bda22d5d81c3af69c74df66fc1400f33c012c0bbc231
fetch "$OGA/Fantozzi-footsteps.7z" \
	415d360e0911c1c1c5355ee94023b772e6f4044f59b9b580610e7dbffd1840fd
fetch "$OGA/crickets-oneloop.mp3" \
	3b26c4d529c722716eac9eab52f64cf4e7507d35f8cd4e01ff08b097a2746cbd
fetch "$OGA/windy_ambiance.ogg" \
	3ae3bcf15ae9d698eaad4effe4f76f245f9d25650eab7b082460e22975f9eee2
fetch "$OGA/amb_fridge_loop_1.wav" \
	29552adc5e05144fbad4f80ccb033e4645b8e33755869f4a4253f4d772cfaa28
fetch "$OGA/wind%20background%20noise%202.wav" \
	9f1fd5c8b37949e6889a7f6acbd822f66e0ab4e918d72bda58d8d8c2c7e85a80
fetch "$OGA/scrapes.zip" \
	9598070ddd77ed99e922df1d4472a249624adcd945794d1b6eba88ac77f6a014
fetch "$OGA/qubodupSqueakyRat.7z" \
	966649ba0e136ec2d473623e15d11710b7fcc8f73a30897758453e8d43bb75a7
fetch "$OGA/100-CC0-wood-metal-SFX.zip" \
	be6eba63b03409ac0c77787a956b1503a7c186403d04aef9725c52644a4b7878
fetch "$OGA/MoreSounds.zip" \
	9428c1437137d9ea06ba94e13da12488d4c57990a1c32d83db9e7707e69fb3af
fetch "$OGA/adding_salt_01.ogg" \
	94629e6e149af81a4edf24e1f8716609b24587e9b0ab1e32584eb0104e34ccc8
fetch "$OGA/steam_hisses.zip" \
	7dc5ae6f43ef0e9a47b8333e1e1508463cb64877ab06baa0259c643a9ab4677f
fetch "$OGA/flame.ogg" \
	c1eaafba3746374c68c30dc8b7ec895dac0e1e66064522f03340dc9b2da4a2cd
fetch "$OGA/ignition.flac" \
	bd8281bcee65bc705755fd36bdf40d04fadddd474f52fd481233523e178b4ea1
fetch "$OGA/iron_door.ogg" \
	671806b73f5f917a435aa5a51ce0fc6366d2b07778102ad0d0c54ff7ef01e752
fetch "$OGA/creaky_door_hinge.wav" \
	8322ae01dd97c6cbb96fe3536a38ba736205b0bf3e6aa3c714236bf9fdb1db81
fetch "$OGA/horrorbreathing.zip" \
	5984aa9d197885ab110c31ea0ba382d3f47d12b93449f8942e1cf96b0449462c
fetch "$OGA/ghostbreath.flac" \
	f371839853a5dff7dbd5a8c81368f5cfab587f567df5ba962e981d4392c530bc
fetch "$OGA/sounds-of-madness-ogg.zip" \
	9b06b7581608da15ec635ab4c83f4d3c110027c3bb8db43f0be3259b23856c27
fetch "$OGA/scream_horror1.mp3" \
	68a0ad4a8f147f3a895ed17549132b31294a8185822d3d4d5c240053bef9cf14
fetch "$OGA/jumpscare.wav" \
	726150f431456318539816ccffff1233accb03bb44047140f689ecb7069f908d
fetch "$OGA/horror_hit_soundpack_1.zip" \
	4bbdba64225d2ad2f5d23a04d71ccb18e6567c42f972a7f2dcb66d8acc5ed4f3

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
# Possums in the roof: scurrying and chitters through the ceiling, over the low
# thumps of something heavy on the plaster (a soft impact, an octave down).
# possum <in> <out> <filter> <thump2_ms> <thump3_ms>
possum() {
	local t
	t=$(find_one impact impactSoft_heavy_001.ogg)
	ffmpeg -hide_banner -loglevel error -y -i "$1" -i "$t" -i "$t" -i "$t" -filter_complex \
		"[0]$3,aformat=channel_layouts=mono[a];[2]adelay=$4|$4[c];[3]adelay=$5|$5[d];[1][c][d]amix=inputs=3:normalize=0,asetrate=44100*0.5,aresample=44100,lowpass=f=300,aformat=channel_layouts=mono,volume=0.5[t];[a][t]amix=inputs=2:normalize=0:duration=longest" \
		"$WORK/possum.wav"
	shot "$WORK/possum.wav" "$2" anull -4
}
possum "$X/scrapes/scrape-4.wav" "$OUT/world/possum_1.wav" \
	"lowpass=f=1800,asetrate=44100*0.8,aresample=44100" 450 1100
possum "$(find_one rat qubodupSqueakyRatAttack.flac)" "$OUT/world/possum_2.wav" \
	"asetrate=44100*0.6,aresample=44100,lowpass=f=2500,apad=pad_dur=0.3" 300 700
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
# The possession scream as three overlapping 4 s one-shot takes, played one after another,
# over its pitched-down distorted twin, which loops.
take=1
for cut in 0.25:4.25 3.5:7.5 6.8:10.8; do
	shot "$DL/scream_horror1.mp3" "$OUT/voice/scream_$take.wav" \
		"atrim=$cut,asetpts=PTS-STARTPTS,afade=t=in:d=0.05,afade=t=out:st=3.8:d=0.2" -1
	take=$((take + 1))
done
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
