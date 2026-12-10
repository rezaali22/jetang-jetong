## The prototype's little synth beeps (its tone() helper), made as short
## [AudioStreamWAV]s: a square or sawtooth wave that fades out fast and can
## slide to another pitch. Used for the 3-2-1-GO, TIME UP, the sudden death
## siren and the hit buzz; real recordings are used everywhere else.
##
## Example:
##   player.stream = MeledakTones.tone(440.0, 0.12)
##   player.play()
class_name MeledakTones
extends RefCounted

enum Wave { SQUARE, SAW }

const RATE := 22050
const PEAK := 0.55

static var _cache := {}


## A beep of [param freq] Hz lasting [param seconds], fading out; with
## [param slide] > 0 the pitch glides there (exponentially, as in Web Audio).
static func tone(freq: float, seconds: float, wave: Wave = Wave.SQUARE, slide: float = 0.0) -> AudioStreamWAV:
	var k := "%s:%s:%d:%s" % [freq, seconds, wave, slide]
	if _cache.has(k):
		return _cache[k]
	var n := int(RATE * (seconds + 0.02))
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := freq if slide <= 0.0 else freq * pow(slide / freq, minf(1.0, t / seconds))
		phase = fmod(phase + f / RATE, 1.0)
		var v := (1.0 if phase < 0.5 else -1.0) if wave == Wave.SQUARE else phase * 2.0 - 1.0
		# Web Audio's exponential ramp to 0.0001 over the length.
		var env := pow(0.0001, minf(1.0, t / seconds))
		data.encode_s16(i * 2, int(clampf(v * env * PEAK, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	_cache[k] = s
	return s
