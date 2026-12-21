package hxvlc.flixel;

#if flixel
import flixel.FlxG;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.util.FlxSignal.FlxTypedSignal;
import flixel.util.FlxSignal;
import hxvlc.openfl.Location;

/**
 * Plays videos one after another without a black gap between them.
 * Two video sprites take turns: while one plays, the next video is already opened and paused
 * in the other, so it starts right away when the first one ends.
 *
 * ```haxe
 * var playlist = new FlxVideoPlaylist(FIT);
 * playlist.addVideo("assets/videos/intro.mp4");
 * playlist.addVideo("assets/videos/part2.mp4");
 * playlist.onFinished.add(() -> startGame());
 * add(playlist);
 * playlist.start();
 * ```
 */
class FlxVideoPlaylist extends FlxTypedGroup<FlxVideoSprite>
{
	/**
	 * The videos, in order.
	 */
	public var locations(default, null):Array<Location> = [];

	/**
	 * Index of the video playing, or `-1` before `start()`.
	 */
	public var index(default, null):Int = -1;

	/**
	 * Start over from the first video after the last one.
	 */
	public var loopPlaylist:Bool = false;

	/**
	 * Options passed to every video when it is opened.
	 */
	public var options:Null<Array<String>> = null;

	/**
	 * Dispatched when a video starts, with its index.
	 */
	public final onVideoStart:FlxTypedSignal<Int->Void> = new FlxTypedSignal<Int->Void>();

	/**
	 * Dispatched when the last video ended and the playlist does not loop.
	 */
	public final onFinished:FlxSignal = new FlxSignal();

	/**
	 * The sprite showing the video playing right now.
	 */
	public var current(get, never):Null<FlxVideoSprite>;

	/**
	 * Whether a video is playing.
	 */
	public var playing(get, never):Bool;

	@:noCompletion
	private var players:Array<FlxVideoSprite> = [];

	@:noCompletion
	private var active_:Int = 0;

	@:noCompletion
	private var preparedIndex:Int = -1;

	@:noCompletion
	private var switching:Bool = false;

	/**
	 * @param fitMode How each video is fitted to the screen.
	 */
	public function new(fitMode:FlxVideoFitMode = FIT)
	{
		super(2);

		for (i in 0...2)
		{
			final player:FlxVideoSprite = new FlxVideoSprite();
			player.fitMode = fitMode;
			player.visible = false;
			player.active = true;
			final playerIndex:Int = i;
			if (player.bitmap != null)
				player.bitmap.onEndReached.add(() -> onPlayerEnded(playerIndex));
			players.push(player);
			add(player);
		}
	}

	/**
	 * Adds a video at the end.
	 */
	public function addVideo(location:Location):FlxVideoPlaylist
	{
		locations.push(location);
		if (index >= 0 && preparedIndex < 0)
			prepare(nextIndex());
		return this;
	}

	/**
	 * Starts from a video.
	 */
	public function start(from:Int = 0):Bool
	{
		if (locations.length == 0 || from < 0 || from >= locations.length)
			return false;

		for (player in players)
			player.stop();

		active_ = 0;
		preparedIndex = -1;
		return playAt(from, players[active_], false);
	}

	/**
	 * Goes to the next video right away.
	 */
	public function next():Bool
	{
		final target:Int = nextIndex();
		if (target < 0)
		{
			stopAll();
			onFinished.dispatch();
			return false;
		}

		return swapTo(target);
	}

	/**
	 * Goes back to the previous video.
	 */
	public function previous():Bool
	{
		if (index <= 0)
			return index == 0 && playAt(0, players[active_], false);

		return swapTo(index - 1);
	}

	/**
	 * Pauses the video playing.
	 */
	public function pause():Void
	{
		current?.pause();
	}

	/**
	 * Plays the paused video again.
	 */
	public function resume():Void
	{
		current?.resume();
	}

	/**
	 * Stops and hides every video.
	 */
	public function stopAll():Void
	{
		for (player in players)
		{
			player.stop();
			player.visible = false;
		}
		index = -1;
		preparedIndex = -1;
	}

	@:noCompletion
	private function onPlayerEnded(playerIndex:Int):Void
	{
		if (playerIndex != active_ || switching)
			return;

		FlxG.signals.postUpdate.addOnce(function():Void
		{
			if (playerIndex == active_)
				next();
		});
	}

	@:noCompletion
	private function swapTo(target:Int):Bool
	{
		final previousPlayer:FlxVideoSprite = players[active_];
		active_ = 1 - active_;
		final player:FlxVideoSprite = players[active_];

		final ready:Bool = preparedIndex == target;
		final ok:Bool = playAt(target, player, ready);

		switching = true;
		previousPlayer.stop();
		previousPlayer.visible = false;
		switching = false;

		return ok;
	}

	@:noCompletion
	private function playAt(target:Int, player:FlxVideoSprite, alreadyPrepared:Bool):Bool
	{
		index = target;

		if (!alreadyPrepared && !player.load(locations[target], options))
			return false;

		preparedIndex = -1;
		player.visible = true;

		var ok:Bool = true;
		if (alreadyPrepared)
			player.resume();
		else
			ok = player.play();
		onVideoStart.dispatch(target);

		final upcoming:Int = nextIndex();
		if (upcoming >= 0)
			prepare(upcoming);

		return ok;
	}

	@:noCompletion
	private function prepare(target:Int):Void
	{
		final spare:FlxVideoSprite = players[1 - active_];
		spare.visible = false;
		if (spare.precache(locations[target], options))
			preparedIndex = target;
		else
			preparedIndex = -1;
	}

	@:noCompletion
	private function nextIndex():Int
	{
		if (locations.length == 0)
			return -1;

		if (index + 1 < locations.length)
			return index + 1;

		return loopPlaylist ? 0 : -1;
	}

	@:noCompletion
	private function get_current():Null<FlxVideoSprite>
	{
		return index >= 0 ? players[active_] : null;
	}

	@:noCompletion
	private function get_playing():Bool
	{
		final player:Null<FlxVideoSprite> = current;
		return player != null && player.isPlaying;
	}

	override public function destroy():Void
	{
		onVideoStart.removeAll();
		onFinished.removeAll();
		players = [];
		super.destroy();
	}
}
#end
