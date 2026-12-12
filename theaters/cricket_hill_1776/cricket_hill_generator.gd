class_name CricketHillGenerator
extends VoxelGeneratorScript
## Thread-safe SDF generator for the Cricket Hill coastal bluff.


func _get_used_channels_mask() -> int:
	return 1 << VoxelBuffer.CHANNEL_SDF


func _generate_block(out_buffer: VoxelBuffer, origin_in_voxels: Vector3i, lod: int) -> void:
	var size: Vector3i = out_buffer.get_size()
	var stride: int = 1 << lod
	var channel: int = VoxelBuffer.CHANNEL_SDF
	# Clamp keeps a stable band around the surface so Transvoxel doesn't leave holes.
	var clamp_dist := 3.0 * float(stride)

	for rz in size.z:
		var wz: float = float(origin_in_voxels.z + rz * stride)
		for rx in size.x:
			var wx: float = float(origin_in_voxels.x + rx * stride)
			for ry in size.y:
				var wy: float = float(origin_in_voxels.y + ry * stride)
				var sdf: float = CricketHillLandscape.sdf_at(wx, wy, wz)
				sdf = clampf(sdf, -clamp_dist, clamp_dist)
				out_buffer.set_voxel_f(sdf / float(stride), rx, ry, rz, channel)
