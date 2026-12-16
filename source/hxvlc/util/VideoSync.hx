package hxvlc.util;

import hxvlc.openfl.Video;

import lime.app.Event;

/**
 * Keeps a video in step with an outside clock, like a song.
 *
 * Small drifts are fixed by nudging the playback rate, big ones by seeking.
 * It also pauses the video while the clock stands still and holds it at the start until the clock reaches `offset`.
 *
 * ```haxe
 * final sync:VideoSync = new VideoSync(() -> FlxG.sound.music.time);
 * // every frame
 * sync.update(video, elapsed);
 * ```
 */
class VideoSync
{
	/**
	 * Returns the clock time in milliseconds. Nothing is synced while this is `null`.
	 */
	public var source:Null<Void->Float>;

	/**
	 * Returns how fast the clock runs, like a song's pitch. When `null`, `baseRate` is used.
	 */
	public var rateSource:Null<Void->Float>;

	/**
	 * Clock time in milliseconds where the video starts.
	 */
	public var offset:Float = 0;

	/**
	 * Playback rate used when nothing needs fixing.
	 */
	public var baseRate:Float = 1;

	/**
	 * Drift in milliseconds that starts a rate nudge.
	 */
	public var softThreshold:Float = 35;

	/**
	 * Drift in milliseconds that makes the video seek.
	 */
	public var hardThreshold:Float = 300;

	/**
	 * Largest rate change used to catch up, as a fraction of the rate.
	 */
	public var maxRateAdjust:Float = 0.1;

	/**
	 * Seconds a rate nudge takes to remove the drift.
	 */
	public var catchUpTime:Float = 1.5;

	/**
	 * Milliseconds to wait after a seek before checking the drift again.
	 */
	public var seekCooldown:Float = 600;

	/**
	 * Pause the video while the clock stands still.
	 */
	public var followPause:Bool = true;

	/**
	 * Wrap the clock time around the video length.
	 */
	public var loop:Bool = false;

	/**
	 * Whether syncing is on.
	 */
	public var enabled:Bool = true;

	/**
	 * How far the video is from the clock in milliseconds. Positive means the video is ahead.
	 */
	public var drift(default, null):Float = 0;

	/**
	 * How many times the video had to seek to catch up.
	 */
	public var resyncs(default, null):Int = 0;

	/**
	 * Dispatched with the drift every time the video seeks to catch up.
	 */
	public var onResync(default, null):Event<Float->Void> = new Event<Float->Void>();

	public var active(get, never):Bool;

	var anchorRaw:Float = -1;
	var anchorStamp:Float = 0;
	var lastSource:Float = Math.NaN;
	var lastSourceStamp:Float = 0;
	var cooldownUntil:Float = 0;
	var heldBySync:Bool = false;
	var appliedRate:Float = -1;

	public function new(?source:Void->Float, offset:Float = 0):Void
	{
		this.source = source;
		this.offset = offset;
	}

	/**
	 * Where the video should be right now in milliseconds, or `NaN` when there is no clock.
	 */
	public function targetTime(?length:Float):Float
	{
		if (source == null)
			return Math.NaN;

		var target:Float = source() - offset;
		if (!Math.isFinite(target))
			return Math.NaN;
		if (loop && length != null && length > 0 && target > 0)
			target %= length;
		return target;
	}

	/**
	 * Checks the drift and fixes it. Call once per frame.
	 */
	public function update(video:Null<Video>, elapsed:Float):Void
	{
		if (!active || video == null)
			return;

		final now:Float = haxe.Timer.stamp() * 1000;
		final length:Float = haxe.Int64.toInt(video.length);
		final target:Float = targetTime(length);
		if (Math.isNaN(target))
			return;

		final rate:Float = clockRate();
		final clockMoving:Bool = clockAdvanced(target, now, elapsed);

		if (target < 0)
		{
			if (video.isPlaying)
			{
				video.pause();
				heldBySync = true;
			}
			if (haxe.Int64.toInt(video.time) > 0)
				video.time = 0;
			resetAnchor();
			drift = target;
			return;
		}

		if (length > 0 && target >= length && !loop)
		{
			drift = 0;
			return;
		}

		if (followPause)
		{
			if (!clockMoving && video.isPlaying)
			{
				video.pause();
				heldBySync = true;
				resetAnchor();
				return;
			}
			if (clockMoving && heldBySync && !video.isPlaying)
			{
				video.resume();
				heldBySync = false;
				seekTo(video, target, now);
				return;
			}
		}

		if (heldBySync && video.isPlaying && clockMoving)
			heldBySync = false;

		if (heldBySync && !video.isPlaying)
		{
			if (clockMoving)
			{
				video.resume();
				heldBySync = false;
				seekTo(video, target, now);
			}
			return;
		}

		if (!video.isPlaying)
			return;

		final videoTime:Float = estimate(haxe.Int64.toInt(video.time), now, video.rate);
		drift = videoTime - target;

		if (now < cooldownUntil)
		{
			applyRate(video, rate);
			return;
		}

		final distance:Float = Math.abs(drift);
		if (distance >= hardThreshold)
		{
			seekTo(video, target, now);
			applyRate(video, rate);
			resyncs++;
			onResync.dispatch(drift);
		}
		else if (distance >= softThreshold)
		{
			final adjust:Float = Math.max(-maxRateAdjust, Math.min(maxRateAdjust, drift / (catchUpTime * 1000)));
			applyRate(video, rate * (1 - adjust));
		}
		else if (distance < softThreshold * 0.5)
		{
			applyRate(video, rate);
		}
	}

	/**
	 * Seeks the video to the clock right away.
	 */
	public function snap(video:Null<Video>):Void
	{
		if (video == null)
			return;
		final target:Float = targetTime(haxe.Int64.toInt(video.length));
		if (Math.isNaN(target))
			return;
		seekTo(video, Math.max(0, target), haxe.Timer.stamp() * 1000);
	}

	/**
	 * Forgets the clock history, for example after the clock jumped.
	 */
	public function reset():Void
	{
		resetAnchor();
		lastSource = Math.NaN;
		cooldownUntil = 0;
		heldBySync = false;
		appliedRate = -1;
		drift = 0;
	}

	function clockRate():Float
	{
		if (rateSource != null)
		{
			final value:Float = rateSource();
			if (Math.isFinite(value) && value > 0)
				return value;
		}
		return baseRate;
	}

	function clockAdvanced(target:Float, now:Float, elapsed:Float):Bool
	{
		if (Math.isNaN(lastSource) || target != lastSource)
		{
			final first:Bool = Math.isNaN(lastSource);
			final jumped:Bool = !first && Math.abs(target - lastSource) > Math.max(hardThreshold, elapsed * 1000 * 4 + 100);
			final moved:Bool = first || jumped || target > lastSource;
			lastSource = target;
			lastSourceStamp = now;
			if (jumped)
				cooldownUntil = 0;
			return moved;
		}
		return now - lastSourceStamp < 150;
	}

	function estimate(raw:Float, now:Float, rate:Float):Float
	{
		if (raw != anchorRaw)
		{
			anchorRaw = raw;
			anchorStamp = now;
			return raw;
		}
		final guess:Float = raw + (now - anchorStamp) * rate;
		return Math.min(guess, raw + 400);
	}

	function seekTo(video:Video, target:Float, now:Float):Void
	{
		video.time = haxe.Int64.fromFloat(Math.max(0, target));
		resetAnchor();
		cooldownUntil = now + seekCooldown;
	}

	function applyRate(video:Video, rate:Float):Void
	{
		if (Math.abs(rate - appliedRate) < 0.004)
			return;
		appliedRate = rate;
		video.rate = rate;
	}

	function resetAnchor():Void
	{
		anchorRaw = -1;
		anchorStamp = 0;
	}

	function get_active():Bool
	{
		return enabled && source != null;
	}
}
