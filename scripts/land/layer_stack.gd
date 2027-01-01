class_name LayerStack
extends Texture2DArrayRD
## Square pictures of one size in a stack on the graphics card, each replaced by itself.
##
## Not a Texture2DArray: made on another core, the pictures it begins with are still on their way to the card when
## the first real ones are written, and arrive after them. Those stayed empty for good: far mountains hung down as curtains.
## This one begins with nothing, so nothing can come late. Whoever shows it has to know which layers were put().

var _device: RenderingDevice
var _on_card: RID


const FORMATS: Dictionary[Image.Format, RenderingDevice.DataFormat] = {Image.FORMAT_L8: RenderingDevice.DATA_FORMAT_R8_UNORM,
	Image.FORMAT_RF: RenderingDevice.DATA_FORMAT_R32_SFLOAT, Image.FORMAT_RGBA8: RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM}


## On the main thread. of: the format of the pictures, one of FORMATS.
static func make(side: int, layers: int, of: Image.Format) -> LayerStack:
	var stack := LayerStack.new()
	var format := RDTextureFormat.new()
	format.width = side
	format.height = side
	format.array_layers = layers
	format.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	format.format = FORMATS[of]
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	stack._device = RenderingServer.get_rendering_device()
	stack._on_card = stack._device.texture_create(format, RDTextureView.new())
	stack.texture_rd_rid = stack._on_card
	return stack


func put(picture: Image, layer: int) -> void:
	_device.texture_update(_on_card, layer, picture.get_data())


## What lies on the card, slow: for tests.
func read_back(layer: int) -> PackedByteArray:
	return _device.texture_get_data(_on_card, layer)


func _notification(what: int) -> void:
	# Freed with the last material that shows it.
	if what == NOTIFICATION_PREDELETE and _on_card.is_valid():
		texture_rd_rid = RID()
		_device.free_rid(_on_card)
