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
	# Three kinds happened: two of each, and no more.
	assert_int(album.photos.size()).is_equal(kinds.size() * PhotoAlbum.OF_A_KIND)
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
	assert_int(album.empty().size()).is_equal(kinds.size() * PhotoAlbum.OF_A_KIND)
	assert_array(album.best()).is_empty()


func test_a_kind_of_moment_comes_once_on_a_page() -> void:
	var album: PhotoAlbum = PhotoAlbum.new()
	# The best of the evening is a goose, again and again, but five other things happened.
	for who: int in 4:
		album.take(_photo(Incident.Kind.BITE, who, 0.6))
		album.take(_photo(Incident.Kind.BONK, who, 0.6))
	for kind: Incident.Kind in [
		Incident.Kind.CRASH, Incident.Kind.RESCUE, Incident.Kind.SWIM, Incident.Kind.HAT
	]:
		album.take(_photo(kind, 0, 0.2))
	var kinds: Dictionary[int, int] = {}
	for photo: PhotoBooth.Photo in album.best():
		kinds[photo.incident.kind] = kinds.get(photo.incident.kind, 0) + 1
	assert_int(kinds.size()).is_equal(PhotoAlbum.SHOWN)
	# One kind less: the page is full all the same, with one kind twice and none three times.
	album.photos = album.photos.filter(
		func(photo: PhotoBooth.Photo) -> bool: return photo.incident.kind != Incident.Kind.CRASH
	)
	kinds.clear()
	for photo: PhotoBooth.Photo in album.best():
		kinds[photo.incident.kind] = kinds.get(photo.incident.kind, 0) + 1
	assert_int(kinds.size()).is_equal(PhotoAlbum.SHOWN - 1)
	assert_int(kinds.values().max()).is_equal(2)


func test_a_picture_without_a_face_stays_out() -> void:
	var album: PhotoAlbum = PhotoAlbum.new()
	var back: PhotoBooth.Photo = _photo(Incident.Kind.BITE, 0, 0.6)
	back.has_face = false
	assert_object(album.take(back)).is_same(back)
	var speck: PhotoBooth.Photo = _photo(Incident.Kind.BITE, 0, PhotoAlbum.LEAST_FACE * 0.5)
	assert_object(album.take(speck)).is_same(speck)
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
			var other: String = FaultDesk.caption_of(incident, names, true)
			assert_str(other).is_not_equal(line)
			assert_str(other).not_contains("COURT_PHOTO")
			captions.append(line)
			captions.append(other)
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
