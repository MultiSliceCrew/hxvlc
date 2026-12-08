package hxvlc.util;

enum abstract VideoQuality(Int) from Int to Int
{
	var LOW = 0;
	var BALANCED = 1;
	var HIGH = 2;
	var ULTRA = 3;

	public static var defaultQuality:VideoQuality = #if mobile BALANCED #else HIGH #end;

	public static function fromString(value:String):VideoQuality
	{
		return switch (value == null ? '' : value.toLowerCase())
		{
			case 'low': LOW;
			case 'balanced' | 'medium': BALANCED;
			case 'ultra' | 'max': ULTRA;
			default: HIGH;
		}
	}

	public function options():Array<String>
	{
		final result:Array<String> = [':avcodec-threads=0'];

		switch (cast this : VideoQuality)
		{
			case LOW:
				result.push(':avcodec-skiploopfilter=4');
				result.push(':avcodec-fast');
				result.push(':avcodec-hurry-up');
				result.push(':avcodec-hw=any');
			case BALANCED:
				result.push(':avcodec-skiploopfilter=1');
				result.push(':avcodec-hw=any');
			case HIGH:
				result.push(':avcodec-skiploopfilter=0');
				result.push(':avcodec-skip-frame=0');
				result.push(':no-avcodec-fast');
				result.push(':no-avcodec-hurry-up');
				result.push(':avcodec-hw=any');
				result.push(':deinterlace=-1');
				result.push(':deinterlace-mode=yadif');
			case ULTRA:
				result.push(':avcodec-skiploopfilter=0');
				result.push(':avcodec-skip-frame=0');
				result.push(':avcodec-skip-idct=0');
				result.push(':no-avcodec-fast');
				result.push(':no-avcodec-hurry-up');
				result.push(':avcodec-hw=none');
				result.push(':deinterlace=-1');
				result.push(':deinterlace-mode=yadif2x');
		}

		return result;
	}

	public function smoothing():Bool
	{
		return this != LOW;
	}

	public function toString():String
	{
		return switch (cast this : VideoQuality)
		{
			case LOW: 'low';
			case BALANCED: 'balanced';
			case HIGH: 'high';
			case ULTRA: 'ultra';
		}
	}
}
