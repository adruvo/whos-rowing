class_name AlbumFile
extends RefCounted
## Writes a photo album as a picture into the folder of pictures of whoever plays. On this computer
## and nowhere else: nothing of it is ever sent.

const FOLDER: String = "Whos Rowing"
## Where there is no such folder (a console, a bare Linux).
const INSTEAD: String = "user://photos"

## Tools and tests put their pictures somewhere else.
static var place: String = ""


static func folder() -> String:
	if not place.is_empty():
		return place
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pictures.is_empty() or not DirAccess.dir_exists_absolute(pictures):
		return ProjectSettings.globalize_path(INSTEAD)
	return pictures.path_join(FOLDER)


## A name that no other album has: the second it was saved in, and a number after that.
static func fresh_path(time: Dictionary) -> String:
	var stem: String = (
		"whos-rowing %04d-%02d-%02d %02d-%02d-%02d"
		% [time["year"], time["month"], time["day"], time["hour"], time["minute"], time["second"]]
	)
	var path: String = folder().path_join(stem + ".png")
	var number: int = 2
	while FileAccess.file_exists(path):
		path = folder().path_join("%s (%d).png" % [stem, number])
		number += 1
	return path


static func write(picture: Image, path: String) -> Error:
	if picture == null or picture.is_empty():
		return ERR_INVALID_DATA
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return error if error != OK else picture.save_png(path)
