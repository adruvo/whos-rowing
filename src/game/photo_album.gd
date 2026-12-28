class_name PhotoAlbum
extends RefCounted
## The best photographs of a whole voyage (PhotoBooth), kept on this machine and nowhere else: what
## AlbumPage shows at the end. Holds a few more than a page has room for, so that it can choose
## different people in different trouble.

const ROOM: int = 10
const SHOWN: int = 6
## A face this big (part of the height) is a good picture, a smaller one is worth less.
const BIG_FACE: float = 0.34
const FAR_FACE: float = 0.6
const HIDDEN_FACE: float = 0.5
## The same thing again, and the same one again.
const SAME_KIND: float = 0.35
const SAME_ONE: float = 0.75

var photos: Array[PhotoBooth.Photo] = []


## Takes the album apart for a new voyage and gives back what was in it.
func empty() -> Array[PhotoBooth.Photo]:
	var old: Array[PhotoBooth.Photo] = photos
	photos = []
	return old


## Returns what fell out for it: null for nothing, the new one itself when it is worth least.
func take(photo: PhotoBooth.Photo) -> PhotoBooth.Photo:
	photos.append(photo)
	if photos.size() <= ROOM:
		return null
	var out: PhotoBooth.Photo = photos[0]
	for other: PhotoBooth.Photo in photos:
		if worth(other, photos) < worth(out, photos):
			out = other
	photos.erase(out)
	return out


## among: pictures it is compared with, those that are like it make it cheaper.
static func worth(photo: PhotoBooth.Photo, among: Array[PhotoBooth.Photo]) -> float:
	var value: float = photo.incident.weight()
	value *= 1.0 if photo.face >= BIG_FACE else FAR_FACE
	value *= 1.0 if photo.is_clean else HIDDEN_FACE
	for other: PhotoBooth.Photo in among:
		if other == photo:
			continue
		value *= SAME_KIND if other.incident.kind == photo.incident.kind else 1.0
		value *= SAME_ONE if other.incident.who == photo.incident.who else 1.0
	return value


## The pictures of the page, in the order they were taken.
func best(most: int = SHOWN) -> Array[PhotoBooth.Photo]:
	var chosen: Array[PhotoBooth.Photo] = []
	while chosen.size() < mini(most, photos.size()):
		var top: PhotoBooth.Photo = null
		var value: float = -1.0
		for photo: PhotoBooth.Photo in photos:
			var now: float = worth(photo, chosen)
			if not chosen.has(photo) and now > value:
				top = photo
				value = now
		chosen.append(top)
	chosen.sort_custom(
		func(a: PhotoBooth.Photo, b: PhotoBooth.Photo) -> bool:
			return photos.find(a) < photos.find(b)
	)
	return chosen
