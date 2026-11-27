extends SceneTree
## Génère un .ico multi-résolutions (16/32/48/64/128/256, BGRA 32 bits + masque AND) depuis
## une image source, pour l'icône du .exe Windows. Sortie = argument 1 (chemin absolu .ico),
## source = argument 2 (res:// ou absolu). Format DIB classique (lu par toutes les versions de
## Windows, contrairement au PNG-in-ICO qui n'est pas universel dans les ressources PE).
func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var out_path: String = args[0] if args.size() > 0 else "user://app_icon.ico"
	var src_path: String = args[1] if args.size() > 1 else "res://assets/ui/avatar_default.png"
	var tex := load(src_path) as Texture2D
	if tex == null:
		print("MANQUE source ", src_path); quit(1); return
	var base := tex.get_image()
	if base.is_compressed(): base.decompress()
	base.convert(Image.FORMAT_RGBA8)

	var sizes := [16, 32, 48, 64, 128, 256]
	var entries: Array = []           # chaque entrée = PackedByteArray du bloc DIB complet
	for s: int in sizes:
		var im := base.duplicate() as Image
		im.resize(s, s, Image.INTERPOLATE_LANCZOS)
		entries.append(_dib_for(im, s))

	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	# ICONDIR
	buf.put_u16(0)                    # reserved
	buf.put_u16(1)                    # type = icône
	buf.put_u16(sizes.size())         # nombre d'images
	var offset := 6 + 16 * sizes.size()
	for i in sizes.size():
		var s: int = sizes[i]
		var data: PackedByteArray = entries[i]
		buf.put_u8(0 if s >= 256 else s)   # largeur (0 = 256)
		buf.put_u8(0 if s >= 256 else s)   # hauteur (0 = 256)
		buf.put_u8(0)                      # couleurs palette (0 = pas de palette)
		buf.put_u8(0)                      # réservé
		buf.put_u16(1)                     # plans
		buf.put_u16(32)                    # bits/pixel
		buf.put_u32(data.size())           # taille du bloc
		buf.put_u32(offset)                # offset
		offset += data.size()
	for i in sizes.size():
		buf.put_data(entries[i])

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f == null:
		print("écriture impossible ", out_path); quit(1); return
	f.store_buffer(buf.data_array)
	f.close()
	print("écrit %s  (%d octets, %d tailles)" % [out_path, buf.get_size(), sizes.size()])
	quit()

## Construit le bloc DIB (BITMAPINFOHEADER + XOR BGRA bas-en-haut + masque AND nul) d'une taille.
func _dib_for(im: Image, s: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = false
	# BITMAPINFOHEADER
	b.put_u32(40)                    # biSize
	b.put_32(s)                      # biWidth
	b.put_32(s * 2)                  # biHeight (XOR + AND)
	b.put_u16(1)                     # biPlanes
	b.put_u16(32)                    # biBitCount
	b.put_u32(0)                     # biCompression = BI_RGB
	b.put_u32(0)                     # biSizeImage
	b.put_32(0); b.put_32(0)         # résolutions
	b.put_u32(0); b.put_u32(0)       # palette
	# XOR : pixels BGRA, lignes BAS-EN-HAUT
	for y in range(s - 1, -1, -1):
		for x in s:
			var c := im.get_pixelv(Vector2i(x, y))
			b.put_u8(int(round(c.b * 255.0)))
			b.put_u8(int(round(c.g * 255.0)))
			b.put_u8(int(round(c.r * 255.0)))
			b.put_u8(int(round(c.a * 255.0)))
	# Masque AND : 1 bpp, lignes alignées sur 32 bits, tout à 0 (opacité gérée par l'alpha).
	var row_bytes := int((s + 31) / 32) * 4
	var zero := PackedByteArray()
	zero.resize(row_bytes * s)       # déjà 0
	b.put_data(zero)
	return b.data_array
