extends GdUnitTestSuite
## The photo album at the end of a voyage: which pictures it keeps, and where the page is written.
## Never into the real folder of pictures.

const LabelCheck: GDScript = preload("res://tools/label_check.gd")
const PLACE: String = "user://test_photos"


func before_test() -> void:
	AlbumFile.place = PLACE


func after_test() -> void:
	AlbumFile.place = ""
	TranslationServer.set_locale("en")
	for file: String in DirAccess.get_files_at(PLACE):
		DirAccess.remove_absolute(PLACE.path_join(file))
	DirAccess.remove_absolute(PLACE)


func _photo(kind: Incident.Kind, who: int, face: float) -> PhotoBooth.Photo:
	var photo: PhotoBooth.Photo = PhotoBooth.Photo.new()
	photo.incident = Incident.create(kind, who, Incident.NOBODY, 0)
	photo.face = face
	return photo


func test_it_keeps_different_people_with_large_faces() -> void:
	var album: PhotoAlbum = PhotoAlbum.new()
	var kinds: Array[Incident.Kind] = [
		Incident.Kind.OVERBOARD, Incident.Kind.SWIM, Incident.Kind.FALL
	]
	for round_number: int in 8:
		for index: int in kinds.size():
			album.take(_photo(kinds[index], (round_number + index) % 4, 0.4))
	assert_int(album.photos.size()).is_equal(PhotoAlbum.ROOM)
	var best: Array[PhotoBooth.Photo] = album.best()
	assert_int(best.size()).is_equal(PhotoAlbum.SHOWN)
	var seen: Dictionary[int, bool] = {}
	var last: int = -1
	for photo: PhotoBooth.Photo in best:
		seen[photo.incident.who] = true
		# In the order they were taken.
		assert_int(album.photos.find(photo)).is_greater(last)
		last = album.photos.find(photo)
	assert_int(seen.size()).is_equal(4)
	var far: PhotoBooth.Photo = _photo(Incident.Kind.SWIM, 1, 0.1)
	var near: PhotoBooth.Photo = _photo(Incident.Kind.SWIM, 1, 0.5)
	assert_float(PhotoAlbum.worth(near, [near])).is_greater(PhotoAlbum.worth(far, [far]))
	assert_int(album.empty().size()).is_equal(PhotoAlbum.ROOM)
	assert_array(album.best()).is_empty()


func test_a_page_never_lands_on_another_one() -> void:
	var time: Dictionary = Time.get_datetime_dict_from_unix_time(0)
	var picture: Image = Image.create(8, 8, false, Image.FORMAT_RGB8)
	var first: String = AlbumFile.fresh_path(time)
	assert_int(AlbumFile.write(picture, first)).is_equal(OK)
	assert_bool(FileAccess.file_exists(first)).is_true()
	assert_str(AlbumFile.fresh_path(time)).is_not_equal(first)
	assert_int(AlbumFile.write(null, first)).is_equal(ERR_INVALID_DATA)
	AlbumFile.place = ""
	assert_str(AlbumFile.folder()).is_not_empty()


func test_the_album_has_room_for_every_caption() -> void:
	var names: PackedStringArray = ["Bartholomew", "Bartholomew", "Bartholomew", "Bartholomew"]
	for language: String in ["en", "sk"]:
		TranslationServer.set_locale(language)
		var captions: PackedStringArray = []
		for kind: int in Incident.Kind.size():
			var incident: Incident = Incident.create(kind as Incident.Kind, 0, 1, 0)
			var line: String = FaultDesk.caption_of(incident, names)
			captions.append("%s %s" % [line, tr("ALBUM_AND_AGAIN")])
		for first: int in range(0, captions.size(), PhotoAlbum.SHOWN):
			var some: PackedStringArray = captions.slice(first, first + PhotoAlbum.SHOWN)
			var pictures: Array[Texture2D] = []
			for caption: String in some:
				pictures.append(PlaceholderTexture2D.new())
			var page: AlbumPage = AlbumPage.new()
			page.setup(pictures, some, "Loch Murmur")
			add_child(page)
			await get_tree().process_frame
			await get_tree().process_frame
			var faults: PackedStringArray = LabelCheck.call("find", page)
			assert_array(faults).is_empty()
			remove_child(page)
			page.free()
