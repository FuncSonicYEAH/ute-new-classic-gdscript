class_name ManifestLayer
extends RefCounted
## One room layer of generated/manifest.json (asset or background).

var name : String = ""

## "asset" (GMRAssetLayer) or "background" (GMRBackgroundLayer).
var kind : String = ""
var depth : int = 0
var visible : bool = true

## Background colour as 0xAABBGGRR (background layers only).
var colour : int = 0xFFFFFFFF
var sprite : String = ""
var stretch : bool = false
var h_speed : float = 0.0
var v_speed : float = 0.0
var h_tiled : bool = false
var v_tiled : bool = false

var graphics : Array[ManifestGraphic] = []
