class_name DesktopYouTubeResolver
extends YouTubeResolver

func is_available() -> bool:
	# 18B will provide a packaged desktop resolver; no subprocess is assumed here.
	return false
