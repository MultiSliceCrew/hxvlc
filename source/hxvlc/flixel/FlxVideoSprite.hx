package hxvlc.flixel;

#if flixel
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.FlxGraphic;
import flixel.tweens.FlxEase.EaseFunction;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;

import hxvlc.util.VideoQuality;
import hxvlc.util.VideoSync;

import lime.app.Event;

import openfl.display.BitmapData;

/**
 * This class extends `FlxSprite` to display video files in HaxeFlixel.
 *
 * ```haxe
 * final video:FlxVideoSprite = new FlxVideoSprite(0, 0);
 * video.antialiasing = true;
 * video.fitMode = FIT;
 * video.destroyOnEnd = true;
 * add(video);
 *
 * video.loadAndPlay('assets/videos/video.mp4');
 * ```
 */
class FlxVideoSprite extends FlxSprite
{
	/** The video bitmap object. */
	public var bitmap:Null<FlxInternalVideo>;

	/** How the video is scaled when its size is known and when the game is resized. */
	public var fitMode(default, set):FlxVideoFitMode = NONE;

	/** Centers the sprite on the screen whenever `fitMode` resizes it. */
	public var autoCenter:Bool = true;

	/** Destroys the sprite when the video ends. */
	public var destroyOnEnd:Bool = false;

	/** Volume multiplier on top of the game volume. */
	public var volume(get, set):Float;

	/** Current time in milliseconds. */
	public var time(get, set):Float;

	/** Video length in milliseconds. */
	public var length(get, never):Float;

	/** Playback progress from 0 to 1. */
	public var progress(get, never):Float;

	/** Playback speed. */
	public var rate(get, set):Float;

	/** Whether the video is playing. */
	public var isPlaying(get, never):Bool;

	public var loop:Bool = false;

	public var loops(default, null):Int = 0;

	public var onLoop(default, null):Event<Int->Void> = new Event<Int->Void>();

	public var muted(default, set):Bool = false;

	public var remaining(get, never):Float;

	public var quality(get, set):VideoQuality;

	/**
	 * Keeps this video in step with a clock, see `syncTo` and `syncToSound`.
	 */
	public var sync(default, null):VideoSync = new VideoSync();

	@:noCompletion
	private var mutedVolume:Float = 1;

	@:noCompletion
	private var volumeTween:Null<FlxTween>;

	@:noCompletion
	private var videoGraphic:Null<FlxGraphic>;

	@:noCompletion
	private var pendingPlay:Bool = false;

	/**
	 * Creates a `FlxVideoSprite` at a specified position.
	 * 
	 * @param instance (Optional) The instance of LibVLC to be used for this Video object.
	 * @param x The initial X position of the sprite.
	 * @param y The initial Y position of the sprite.
	 */
	public function new(?instance:#if cpp hxvlc.impl.Instance #else Dynamic #end, ?x:Float = 0, ?y:Float = 0):Void
	{
		super(x, y);

		makeGraphic(1, 1, FlxColor.TRANSPARENT);

		if (VideoQuality.defaultQuality.smoothing())
			antialiasing = true;

		bitmap = new FlxInternalVideo(instance, antialiasing);
		bitmap.onVideoFormatSetup.add(function():Void
		{
			final videoBitmapData:Null<BitmapData> = bitmap?.bitmapData;

			if (videoBitmapData != null)
			{
				final previous:Null<FlxGraphic> = videoGraphic;
				if (videoGraphic != null && videoGraphic.bitmap == videoBitmapData)
				{
					applyFit();
					return;
				}
				scale.set(1, 1);
				videoGraphic = FlxGraphic.fromBitmapData(videoBitmapData, false, null, false);
				videoGraphic.persist = true;
				loadGraphic(videoGraphic);
				if (previous != null && previous != videoGraphic)
				{
					previous.persist = false;
					previous.destroy();
				}
				applyFit();
			}
		});
		bitmap.onEndReached.add(function():Void
		{
			if (loop)
			{
				FlxG.signals.postUpdate.addOnce(restartLoop);
				return;
			}
			if (destroyOnEnd)
				FlxG.signals.postUpdate.addOnce(destroy);
		});
		bitmap.visible = false;
		FlxG.game.addChild(bitmap);
		FlxG.signals.gameResized.add(onGameResized);
	}

	/**
	 * Loads a video and starts it on the next frame, which is when hxvlc can safely begin playback.
	 *
	 * @param location The video to load.
	 * @param options Extra libVLC options.
	 * @return Whether the video loaded.
	 */
	public function loadAndPlay(location:hxvlc.openfl.Location, ?options:Array<String>):Bool
	{
		if (!load(location, options))
			return false;

		if (!pendingPlay)
		{
			pendingPlay = true;
			FlxG.signals.postUpdate.addOnce(function():Void
			{
				pendingPlay = false;
				if (bitmap != null)
					bitmap.play();
			});
		}
		return true;
	}

	/**
	 * Jumps to a time in milliseconds.
	 */
	/**
	 * Keeps the video in step with `source`, a clock in milliseconds.
	 *
	 * @param source Returns the clock time in milliseconds.
	 * @param offset Clock time where the video starts.
	 * @param rateSource Returns how fast the clock runs, like a song's pitch.
	 */
	public function syncTo(source:Void->Float, offset:Float = 0, ?rateSource:Void->Float):FlxVideoSprite
	{
		sync.reset();
		sync.source = source;
		sync.offset = offset;
		sync.rateSource = rateSource;
		sync.enabled = true;
		sync.snap(bitmap);
		return this;
	}

	/**
	 * Keeps the video in step with a sound, following its time and pitch.
	 *
	 * @param sound The sound to follow, `FlxG.sound.music` when `null`.
	 * @param offset Sound time where the video starts.
	 */
	public function syncToSound(?sound:flixel.sound.FlxSound, offset:Float = 0):FlxVideoSprite
	{
		return syncTo(function():Float
		{
			final target:Null<flixel.sound.FlxSound> = sound ?? FlxG.sound.music;
			return target != null && target.exists ? target.time : Math.NaN;
		}, offset, function():Float
		{
			final target:Null<flixel.sound.FlxSound> = sound ?? FlxG.sound.music;
			return target != null && target.exists ? target.pitch : 1;
		});
	}

	/**
	 * Stops following the clock and goes back to the normal rate.
	 */
	public function stopSync():Void
	{
		sync.source = null;
		sync.rateSource = null;
		if (bitmap != null)
			bitmap.rate = sync.baseRate;
		sync.reset();
	}

	/**
	 * Pauses the video while the sprite is invisible or off screen, and plays it again when it shows up.
	 * Saves decoding work for videos in the background of a scene.
	 */
	public var pauseWhenHidden:Bool = false;

	/**
	 * Start of the part repeated by `setLoopRange`, in milliseconds, or `-1` when no part repeats.
	 */
	public var loopStart(default, null):Float = -1;

	/**
	 * End of the part repeated by `setLoopRange`, in milliseconds.
	 */
	public var loopEnd(default, null):Float = -1;

	@:noCompletion
	private var hiddenPaused:Bool = false;

	public override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (bitmap == null)
			return;

		if (pauseWhenHidden)
			checkHidden();

		if (sync.active)
			sync.update(bitmap, elapsed);

		if (loopStart >= 0 && loopEnd > loopStart && bitmap.isPlaying && time >= loopEnd)
		{
			time = loopStart;
			loops++;
			onLoop.dispatch(loops);
		}
	}

	/**
	 * Repeats one part of the video, from `start` to `end` in milliseconds.
	 */
	public function setLoopRange(start:Float, end:Float):Void
	{
		if (end <= start)
		{
			clearLoopRange();
			return;
		}

		loopStart = Math.max(0, start);
		loopEnd = end;

		if (time < loopStart || time >= loopEnd)
			time = loopStart;
	}

	/**
	 * Stops repeating a part of the video.
	 */
	public function clearLoopRange():Void
	{
		loopStart = -1;
		loopEnd = -1;
	}

	/**
	 * Moves the video forward or back, in milliseconds, staying inside the video.
	 */
	public function skipBy(milliseconds:Float):Void
	{
		final total:Float = length;
		var target:Float = time + milliseconds;
		if (target < 0)
			target = 0;
		if (total > 0 && target > total - 1)
			target = total - 1;
		time = target;
	}

	/**
	 * Pauses and shows the next frame.
	 */
	public function stepFrame():Void
	{
		if (bitmap != null)
			bitmap.stepFrame();
	}

	@:noCompletion
	private function checkHidden():Void
	{
		final video:Null<FlxInternalVideo> = bitmap;

		if (video == null)
			return;

		final hidden:Bool = !visible || alpha <= 0 || !isOnScreen();

		if (hidden && !hiddenPaused && video.isPlaying)
		{
			hiddenPaused = true;
			video.pause();
		}
		else if (!hidden && hiddenPaused)
		{
			hiddenPaused = false;
			video.resume();
		}
	}

	public function seek(milliseconds:Float):Void
	{
		time = milliseconds;
	}

	/**
	 * Ends the video right away, firing `onEndReached` like a normal end.
	 */
	public function skip():Void
	{
		if (bitmap == null)
			return;

		loop = false;

		bitmap.stop();
		bitmap.onEndReached.dispatch();
	}

	/**
	 * Scales the sprite to fit or cover a box, keeping the aspect ratio.
	 */
	public function fitVideo(width:Float, height:Float, cover:Bool = false):FlxVideoSprite
	{
		if (frameWidth <= 1 || frameHeight <= 1 || width <= 0 || height <= 0)
			return this;

		final ratioX:Float = width / frameWidth;
		final ratioY:Float = height / frameHeight;
		final ratio:Float = cover ? Math.max(ratioX, ratioY) : Math.min(ratioX, ratioY);
		scale.set(ratio, ratio);
		updateHitbox();
		return this;
	}

	public function fadeVolume(to:Float, duration:Float = 1, ?ease:EaseFunction, ?onComplete:Void->Void):Null<FlxTween>
	{
		cancelVolumeFade();

		if (duration <= 0)
		{
			volume = to;
			if (onComplete != null)
				onComplete();
			return null;
		}

		volumeTween = FlxTween.num(volume, to, duration, {
			ease: ease,
			onComplete: function(_):Void
			{
				volumeTween = null;
				if (onComplete != null)
					onComplete();
			}
		}, function(value:Float):Void
		{
			volume = value;
		});
		return volumeTween;
	}

	public function fadeIn(duration:Float = 1, to:Float = 1, ?ease:EaseFunction, ?onComplete:Void->Void):Null<FlxTween>
	{
		volume = 0;
		return fadeVolume(to, duration, ease, onComplete);
	}

	public function fadeOut(duration:Float = 1, stopAfter:Bool = false, ?ease:EaseFunction, ?onComplete:Void->Void):Null<FlxTween>
	{
		return fadeVolume(0, duration, ease, function():Void
		{
			if (stopAfter)
				stop();
			if (onComplete != null)
				onComplete();
		});
	}

	public function cancelVolumeFade():Void
	{
		if (volumeTween != null)
		{
			volumeTween.cancel();
			volumeTween = null;
		}
	}

	public function snapshot():Null<BitmapData>
	{
		final source:Null<BitmapData> = bitmap?.bitmapData;
		return source != null ? source.clone() : null;
	}

	public function timeString(showRemaining:Bool = false):String
	{
		return formatTime(showRemaining ? remaining : time);
	}

	public static function formatTime(milliseconds:Float):String
	{
		final total:Int = Std.int(Math.max(0, milliseconds) / 1000);
		final hours:Int = Std.int(total / 3600);
		final minutes:Int = Std.int((total % 3600) / 60);
		final seconds:Int = total % 60;
		final secondsText:String = seconds < 10 ? '0$seconds' : '$seconds';

		if (hours > 0)
			return '$hours:${minutes < 10 ? '0$minutes' : '$minutes'}:$secondsText';

		return '$minutes:$secondsText';
	}

	@:noCompletion
	private function restartLoop():Void
	{
		if (bitmap == null || !loop)
			return;

		if (bitmap.restart())
		{
			loops++;
			onLoop.dispatch(loops);
		}
	}

	@:noCompletion
	private function applyFit():Void
	{
		if (frameWidth <= 1 || frameHeight <= 1)
			return;

		switch (fitMode)
		{
			case NONE:
				return;
			case FIT:
				fitVideo(FlxG.width, FlxG.height, false);
			case COVER:
				fitVideo(FlxG.width, FlxG.height, true);
			case STRETCH:
				setGraphicSize(FlxG.width, FlxG.height);
				updateHitbox();
		}

		if (autoCenter)
			screenCenter();
	}

	@:noCompletion
	private function onGameResized(width:Int, height:Int):Void
	{
		applyFit();
	}

	@:inheritDoc(hxvlc.openfl.Video.load)
	public function load(location:hxvlc.openfl.Location, ?options:Array<String>):Bool
	{
		return bitmap != null ? bitmap.load(location, options) : false;
	}

	@:inheritDoc(hxvlc.openfl.Video.precache)
	public function precache(location:hxvlc.openfl.Location, ?options:Array<String>):Bool
	{
		return bitmap != null ? bitmap.precache(location, options) : false;
	}

	@:inheritDoc(hxvlc.openfl.Video.loadFromSubItem)
	public function loadFromSubItem(index:Int, ?options:Array<String>):Bool
	{
		return bitmap != null ? bitmap.loadFromSubItem(index, options) : false;
	}

	@:inheritDoc(hxvlc.openfl.Video.parseWithOptions)
	public function parseWithOptions(parse_flag:Int, timeout:Int):Bool
	{
		return bitmap != null ? bitmap.parseWithOptions(parse_flag, timeout) : false;
	}

	@:inheritDoc(hxvlc.openfl.Video.parseStop)
	public function parseStop():Void
	{
		if (bitmap != null)
			bitmap.parseStop();
	}

	@:inheritDoc(hxvlc.openfl.Video.addSlave)
	public function addSlave(type:Int, location:String, select:Bool):Bool
	{
		return bitmap != null ? bitmap.addSlave(type, location, select) : false;
	}

	/**
	 * Starts playback. With a `location`, loads it first like hxCodec's `play(location, shouldLoop)` did.
	 */
	public function play(?location:hxvlc.openfl.Location, ?shouldLoop:Bool):Bool
	{
		if (bitmap == null)
			return false;
		if (shouldLoop != null)
			loop = shouldLoop;
		if (location != null && !load(location))
			return false;
		return bitmap.play();
	}

	@:inheritDoc(hxvlc.openfl.Video.stop)
	public function stop():Void
	{
		if (bitmap != null)
			bitmap.stop();
	}

	@:inheritDoc(hxvlc.openfl.Video.pause)
	public function pause():Void
	{
		if (bitmap != null)
			bitmap.pause();
	}

	@:inheritDoc(hxvlc.openfl.Video.resume)
	public function resume():Void
	{
		if (bitmap != null)
			bitmap.resume();
	}

	@:inheritDoc(hxvlc.openfl.Video.togglePaused)
	public function togglePaused():Void
	{
		if (bitmap != null)
			bitmap.togglePaused();
	}

	@:dox(hide)
	public override function destroy():Void
	{
		sync.source = null;
		sync.rateSource = null;

		FlxG.signals.gameResized.remove(onGameResized);
		FlxG.signals.postUpdate.remove(restartLoop);

		cancelVolumeFade();
		loop = false;

		super.destroy();

		if (bitmap != null)
		{
			FlxG.removeChild(bitmap);
			bitmap.dispose();
			bitmap = null;
		}

		if (videoGraphic != null)
		{
			videoGraphic.persist = false;
			videoGraphic.destroy();
			videoGraphic = null;
		}
	}

	@:dox(hide)
	public override function kill():Void
	{
		if (bitmap != null)
			bitmap.pause();

		super.kill();
	}

	@:dox(hide)
	public override function revive():Void
	{
		super.revive();

		if (bitmap != null)
			bitmap.resume();
	}

	@:noCompletion
	private function set_fitMode(value:FlxVideoFitMode):FlxVideoFitMode
	{
		fitMode = value;
		applyFit();
		return value;
	}

	@:noCompletion
	private function get_volume():Float
	{
		if (muted)
			return mutedVolume;
		return bitmap != null ? bitmap.volumeAdjust : 0;
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		if (muted)
			return mutedVolume = value;
		if (bitmap != null)
			bitmap.volumeAdjust = value;
		return value;
	}

	@:noCompletion
	private function set_muted(value:Bool):Bool
	{
		if (value == muted)
			return value;

		if (value)
		{
			mutedVolume = bitmap != null ? bitmap.volumeAdjust : 1;
			muted = true;
			if (bitmap != null)
				bitmap.volumeAdjust = 0;
		}
		else
		{
			muted = false;
			if (bitmap != null)
				bitmap.volumeAdjust = mutedVolume;
		}
		return value;
	}

	@:noCompletion
	private function get_remaining():Float
	{
		return Math.max(0, length - time);
	}

	@:noCompletion
	private function get_time():Float
	{
		return bitmap != null ? haxe.Int64.toInt(bitmap.time) : 0;
	}

	@:noCompletion
	private function set_time(value:Float):Float
	{
		if (bitmap != null)
			bitmap.time = haxe.Int64.fromFloat(value);
		return value;
	}

	@:noCompletion
	private function get_length():Float
	{
		return bitmap != null ? haxe.Int64.toInt(bitmap.length) : 0;
	}

	@:noCompletion
	private function get_progress():Float
	{
		final total:Float = length;
		return total > 0 ? Math.min(1, Math.max(0, time / total)) : 0;
	}

	@:noCompletion
	private function get_rate():Float
	{
		return bitmap != null ? bitmap.rate : 1;
	}

	@:noCompletion
	private function set_rate(value:Float):Float
	{
		if (bitmap != null)
			bitmap.rate = value;
		return value;
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return bitmap != null && bitmap.isPlaying;
	}

	@:noCompletion
	private override function set_antialiasing(value:Bool):Bool
	{
		return antialiasing = (bitmap == null ? value : (bitmap.smoothing = value));
	}

	@:noCompletion
	private function get_quality():VideoQuality
	{
		return bitmap != null ? bitmap.quality : VideoQuality.defaultQuality;
	}

	@:noCompletion
	private function set_quality(value:VideoQuality):VideoQuality
	{
		if (bitmap != null)
			bitmap.quality = value;
		antialiasing = value.smoothing();
		return value;
	}
}
#end
