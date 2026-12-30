extends RefCounted

# A tiny hand-cut stencil. Each row is five bits, with bridges in enclosed
# letters. Start just after the LSX numbers reserved for the story and archive.
const LETTERS := {
	" ":[0,0,0,0,0,0,0],
	"A":[14,17,17,17,31,17,17], "E":[31,16,16,30,16,16,31],
	"F":[31,16,16,30,16,16,16], "I":[31,4,4,4,4,4,31],
	"L":[16,16,16,16,16,16,31], "O":[10,17,17,17,17,17,10],
	"R":[30,17,17,26,20,18,17], "S":[15,16,16,14,1,1,30],
	"T":[31,4,4,4,4,4,4], "U":[17,17,17,17,17,17,14],
	"W":[17,17,17,21,21,21,10], "X":[17,17,10,4,10,17,17],
	"0":[14,17,17,17,17,17,14], "1":[4,12,4,4,4,4,14],
	"2":[14,17,1,6,8,16,31], "3":[30,1,1,14,1,1,30],
	"4":[2,6,10,18,31,2,2], "5":[31,16,16,30,1,1,30],
	"6":[14,16,16,30,17,17,14], "7":[31,1,2,2,4,4,8],
	"8":[14,17,17,14,17,17,14], "9":[14,17,17,15,1,1,14]
}


static func atlas() -> ImageTexture:
	var image := Image.create(64,128,false,Image.FORMAT_L8)
	var rows := ["WATER","FUEL OIL"]
	for base in [319,703]:
		for i in 6:
			rows.append("LSX %d" % (base+i))
	for i in rows.size():
		var line: String = rows[i]
		var start := 32 - 3 * line.length()
		for k in line.length():
			var glyph: Array = LETTERS[line[k]]
			for y in 7:
				for x in 5:
					if int(glyph[y]) & (16 >> x):
						image.set_pixel(start + k*6 + x,1 + i*9 + y,Color.WHITE)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
