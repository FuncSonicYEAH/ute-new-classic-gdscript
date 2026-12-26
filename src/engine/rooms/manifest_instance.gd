class_name ManifestInstance
extends RefCounted
## One room instance of generated/manifest.json.

var object : String = ""
var x : float = 0.0
var y : float = 0.0
var scale_x : float = 1.0
var scale_y : float = 1.0
var rotation : float = 0.0
var depth : int = 0
var sprite : String = ""

## Reference InstanceCreationCode assignments applied after the node enters the tree.
var variables : Array[ManifestVariable] = []
