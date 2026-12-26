class_name ManifestRoom
extends RefCounted
## One room entry of generated/manifest.json.

var name : String = ""
var width : float = 0.0
var height : float = 0.0
var instances : Array[ManifestInstance] = []

## Non-instance layers (asset graphics and background colours), back to front.
var layers : Array[ManifestLayer] = []
