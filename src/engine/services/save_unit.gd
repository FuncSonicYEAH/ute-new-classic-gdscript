class_name SaveUnit
extends RefCounted
## Port of the StorageZone base constructor in scripts/Storage/Storage.gml: a save unit that a
## SaveStorage writes into JSON and reads back.
##
## GML StorageZone returns <c>undefined</c> from OnWrite and does nothing in OnRead/OnClear; a unit
## that carries data overrides those hooks (see SaveZone for StorageZoneStruct).


## Port of StorageZone.OnWrite() in scripts/Storage/Storage.gml; <c>undefined</c> is null.
func on_write() -> Variant:
	return null


## Port of StorageZone.OnRead(from) in scripts/Storage/Storage.gml.
func on_read(_from : Variant) -> void:
	pass


## Port of StorageZone.OnClear() in scripts/Storage/Storage.gml.
func on_clear() -> void:
	pass
