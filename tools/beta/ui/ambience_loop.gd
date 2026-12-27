extends RefCounted

# AudioStreamWAV loop points are sample frames, not encoded byte offsets.
# Import can store PCM, IMA ADPCM or QOA; use the native decoded duration.
static func configure(stream: AudioStreamWAV) -> void:
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
