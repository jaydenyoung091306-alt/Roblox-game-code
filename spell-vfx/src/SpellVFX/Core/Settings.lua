-- Global playback settings (the preview tool uses these for pause and slow motion).
return {
	timeScale = 1,
	paused = false,
	maxFrameStep = 0.25, -- a long hitch is clamped so the timeline never teleports through a whole cast
	debug = false,
}
