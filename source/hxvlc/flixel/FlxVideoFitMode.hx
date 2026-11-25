package hxvlc.flixel;

#if flixel
/**
 * How a `FlxVideoSprite` is scaled to the game size.
 */
enum abstract FlxVideoFitMode(Int) from Int to Int
{
	/** Keeps the size the video was loaded with. */
	var NONE = 0;

	/** Scales to fit inside the game, keeping the aspect ratio. */
	var FIT = 1;

	/** Scales to cover the whole game, keeping the aspect ratio and cropping the edges. */
	var COVER = 2;

	/** Stretches to the game size. */
	var STRETCH = 3;
}
#end
