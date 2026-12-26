--[[
	Normalized markers for the non-interactive cast-to-contact interval (see the brief, section 3).
	They are art direction only: they never lengthen an input window or delay a reward.

	0.00  ANTICIPATE  focus shape appears, motes gather, first school cue
	0.15  FORM        the signature shape is built in space
	0.35  HOLD        end of formation; with holdForRelease the cast idles here until release()
	0.40  RELEASE     the shape launches (exactly on this marker)
	0.45  TRAVEL      leading shape heads for the target
	0.80  TOUCH       leading edge reaches the target
	0.86  CONTACT     the one peak: sharp change of shape, brightest contrast
	1.00  SETTLE      slower environmental response finishes; outcome takes over
]]
return {
	ANTICIPATE = 0,
	FORM = 0.15,
	HOLD = 0.35,
	RELEASE = 0.40,
	TRAVEL = 0.45,
	TOUCH = 0.80,
	CONTACT = 0.86,
	SETTLE = 1.0,

	-- Marker names reported through opts.onMarker, so caster animations can stay in sync.
	MARKERS = {
		{ name = "Anticipate", at = 0 },
		{ name = "Form", at = 0.15 },
		{ name = "Release", at = 0.40 },
		{ name = "Travel", at = 0.45 },
		{ name = "Touch", at = 0.80 },
		{ name = "Contact", at = 0.86 },
	},
}
