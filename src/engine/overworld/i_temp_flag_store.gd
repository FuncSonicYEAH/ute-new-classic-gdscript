class_name ITempFlagStore
extends RefCounted
## Storage used for the reference engine's FLAG_TEMP_* values (the "temp" zone of
## Storage_GetTempGeneral). SaveZoneTempStore binds it to SaveService; the default
## MemoryTempStore keeps the overworld usable without a bootstrap.
##
## C# interface members mapped to methods (GDScript has no interfaces; implementations extend this
## class and override them):
##   object? Get(string key, object? fallback) -> func get_flag(key: String, fallback: Variant = null) -> Variant
##   void Set(string key, object? value)       -> func set_flag(key: String, value: Variant) -> void
