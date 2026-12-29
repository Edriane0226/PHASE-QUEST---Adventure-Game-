class_name PicturePixels
extends RefCounted
## The pixels of a picture, for asking which of them are solid, without stopping the graphics card.
## Texture2D.get_image() makes a phone finish all its drawing and copy the whole sheet back: 90 to 160 ms, seen as a
## freeze each time a new object came near. The same pixels are in the imported file, so they are read from there, on a
## worker thread, before they are needed (prepare). A picture asked for sooner is waited for. Only brightness and alpha
## are kept (half the memory). Any picture not stored the usual way still uses get_image().
const BUDGET := 48 * 1024 * 1024 # bytes kept; the pictures not used for the longest time go first

## The layout of an imported, lossless.ctex file (Godot 4.7).
const DATA_FORMAT := 36
const DATA_SIZE := 52
const DATA := 56
const PNG := 1
const WEBP := 2
var _kept: Dictionary = {} # Texture2D -> Image or null, least recently used first
var _jobs: Dictionary = {} # Texture2D -> {"task","path","region","image"}
var _bytes := 0

## Starts reading a picture that will be needed soon.
func prepare(texture: Texture2D) -> void:
	if texture == null or _kept.has(texture) or _jobs.has(texture):
		return
	var job := _source(texture)
	if job.is_empty():
		return
	job.task = WorkerThreadPool.add_task(_work.bind(job), false, "Picture pixels")
	_jobs[texture] = job

## Takes in what the workers have finished.
func collect() -> void:
	for texture: Texture2D in _jobs.keys():
		if WorkerThreadPool.is_task_completed(_jobs[texture].task):
			_finish(texture)

## The picture, or null when it has no pixels to read (a run without a screen).
func of(texture: Texture2D) -> Image:
	if _kept.has(texture):
		var image: Image = _kept[texture]
		_kept.erase(texture)
		_kept[texture] = image
		return image
	if not _jobs.has(texture):
		var job := _source(texture)
		if job.is_empty():
			return _keep(texture, _from_card(texture))
		_work(job)
		return _keep(texture, job.image if job.image != null else _from_card(texture))
	return _finish(texture)

func _finish(texture: Texture2D) -> Image:
	var job: Dictionary = _jobs[texture]
	WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.erase(texture)
	return _keep(texture, job.image if job.image != null else _from_card(texture))

func _keep(texture: Texture2D, image: Image) -> Image:
	_kept[texture] = image
	_bytes += _size(image)
	while _bytes > BUDGET and _kept.size() > 1:
		var oldest: Texture2D = _kept.keys()[0]
		_bytes -= _size(_kept[oldest])
		_kept.erase(oldest)
	return image

static func _size(image: Image) -> int:
	return image.get_data_size() if image != null else 0

static func _from_card(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image != null and image.is_compressed():
		image.decompress()
	return image

## The file behind a picture, and the part of it that is shown. Empty when there is no such file.
static func _source(texture: Texture2D) -> Dictionary:
	var region := Rect2i()
	var whole := texture
	if texture is AtlasTexture:
		if texture.margin != Rect2() or not texture.region.has_area():
			return {}
		region = Rect2i(texture.region)
		whole = texture.atlas
	if not whole is CompressedTexture2D or whole.load_path.get_extension() != "ctex":
		return {}
	return {"path": whole.load_path, "region": region, "image": null}

## In another thread. Reads and writes only the job.
static func _work(job: Dictionary) -> void:
	var image := read(job.path)
	if image == null:
		return
	if job.region.has_area():
		image = image.get_region(job.region)
	image.convert(Image.FORMAT_LA8)
	job.image = image

static func read(path: String) -> Image:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() <= DATA or bytes.slice(0, 4).get_string_from_ascii() != "GST2":
		return null
	var kind := bytes.decode_u32(DATA_FORMAT)
	var packed := bytes.slice(DATA, DATA + bytes.decode_u32(DATA_SIZE))
	var image := Image.new()
	var error := FAILED
	if kind == WEBP:
		error = image.load_webp_from_buffer(packed)
	elif kind == PNG:
		error = image.load_png_from_buffer(packed)
	if error != OK or image.get_width() != bytes.decode_u32(8) or image.get_height() != bytes.decode_u32(12):
		return null
	return image

func close() -> void:
	for job: Dictionary in _jobs.values():
		WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear()
