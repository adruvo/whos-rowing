class_name PhotoAlbum
extends RefCounted
## The best photographs of a whole voyage (PhotoBooth), kept on this machine and nowhere else: what
## AlbumPage shows at the end. Holds more than a page has room for, so that it can choose different
## people in different trouble. A kind of moment comes once on a page, twice only where the voyage
## had too few of them, and a picture without a face in it never.

const ROOM: int = 12
const OF_A_KIND: int = 2
## A face smaller than this (part of the height) cannot be read.
const LEAST_FACE: float = 0.16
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
	if not can_be_read(photo):
		return photo
	photos.append(photo)
	var alike: Array[PhotoBooth.Photo] = photos.filter(
		func(other: PhotoBooth.Photo) -> bool: return other.incident.kind == photo.incident.kind
	)
	if alike.size() <= OF_A_KIND and photos.size() <= ROOM:
		return null
	var out: PhotoBooth.Photo = null
	for other: PhotoBooth.Photo in alike if alike.size() > OF_A_KIND else photos:
		if out == null or worth(other, photos) < worth(out, photos):
			out = other
	photos.erase(out)
	return out


## Somebody in it has a face one can laugh about.
static func can_be_read(photo: PhotoBooth.Photo) -> bool:
	return photo.has_face and photo.face >= LEAST_FACE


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
	for times: int in range(1, OF_A_KIND + 1):
		while chosen.size() < most:
			var top: PhotoBooth.Photo = _next(chosen, times)
			if top == null:
				break
			chosen.append(top)
	chosen.sort_custom(
		func(a: PhotoBooth.Photo, b: PhotoBooth.Photo) -> bool:
			return photos.find(a) < photos.find(b)
	)
	return chosen


## The best of those whose kind is on the page less than so many times, null for none.
func _next(chosen: Array[PhotoBooth.Photo], times: int) -> PhotoBooth.Photo:
	var top: PhotoBooth.Photo = null
	var value: float = -1.0
	for photo: PhotoBooth.Photo in photos:
		var alike: int = 0
		for other: PhotoBooth.Photo in chosen:
			alike += 1 if other.incident.kind == photo.incident.kind else 0
		var now: float = worth(photo, chosen)
		if alike < times and not chosen.has(photo) and now > value:
			top = photo
			value = now
	return top
