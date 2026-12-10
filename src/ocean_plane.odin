package Ocean

import astro "../../src/"
import la "core:math/linalg"
import vk "vendor:vulkan"
import "core:log"

Ocean_Mesh :: struct {
    lod_rings: u32,
    center_transform: astro.Transform,
    lod_transforms: []la.Matrix4f32,
    trapezoid_mesh_idx: i32,
    center_mesh_idx: i32,
    center_size :f32,
    lod_scale_factor: f32,
}


ocean_mesh_init ::proc(self: ^Ocean_Mesh, engine: ^astro.Engine, lod_rings: u32, center_size, starting_density, lod_scale_factor: f32) -> (ok: bool) {
    self.lod_rings = lod_rings
    self.center_size = center_size
    self.lod_scale_factor = lod_scale_factor
    self.lod_transforms = make([]la.Matrix4f32, 4 * lod_rings)

    transition_info : astro.Resolution_Transition_Info = {
        location = .END,
        direction = .DOWN,
        scale = i32(lod_scale_factor)
    }

    self.trapezoid_mesh_idx = astro.generate_trapezoid_45(engine, starting_density, center_size, center_size * lod_scale_factor, transition_info) or_return 
    // test_size :f32 = 8 
    // self.trapezoid_mesh_idx = astro.generate_trapezoid_45(engine, 2, test_size, test_size * lod_scale_factor , transition_info) or_return 




    transform : astro.Transform
    astro.transform_init(&transform)

    inner_length: f32
    outer_length: f32
    scale:f32
    for i in 0..<self.lod_rings {

        if i == 0 {
            inner_length = center_size
            outer_length = center_size * lod_scale_factor
            scale = 1
        } 
        else {
            inner_length = outer_length
            outer_length = inner_length * lod_scale_factor
            scale = scale * lod_scale_factor
        }

        distance:f32 = inner_length / 2

        index :u32 = i * 4

        astro.transform_set_scale(&transform, {scale, scale, 1})



        astro.transform_set_position(&transform, {0, distance, 0})
        astro.transform_set_rotation_degrees(&transform, {0, 0, 0})

        self.lod_transforms[index] = astro.transform_get_matrix(&transform) 

        astro.transform_set_position(&transform, {distance, 0, 0})
        astro.transform_set_rotation_degrees(&transform, {0, 0, 270})
        self.lod_transforms[index +1] = astro.transform_get_matrix(&transform) 

        astro.transform_set_position(&transform, {0, -distance, 0})
        astro.transform_set_rotation_degrees(&transform, {0, 0, 180})
        self.lod_transforms[index + 2] = astro.transform_get_matrix(&transform) 

        astro.transform_set_position(&transform, {-distance, 0, 0})
        astro.transform_set_rotation_degrees(&transform, {0, 0, 90})
        self.lod_transforms[index + 3] = astro.transform_get_matrix(&transform) 
    }
   return true
}

ocean_mesh_draw :: proc(self:^ Ocean_Mesh, scene: ^astro.Scene, engine: ^astro.Engine, cmd: vk.CommandBuffer) {
    ocean: ^Ocean = cast(^Ocean)scene.scene_data_ptr
    mesh := &scene.meshes[self.trapezoid_mesh_idx]

    push_constants := astro.GPU_Draw_Push_Constants {
        vertex_buffer = mesh.mesh_buffers.vertex_buffer_address,
    }

    vk.CmdBindIndexBuffer(cmd, mesh.mesh_buffers.index_buffer.buffer, 0, .UINT32)
    for i in 0..<self.lod_rings * 4 {

        push_constants.world_matrix = self.lod_transforms[i]

        vk.CmdPushConstants(cmd, ocean.render_pipeline.pipeline_layout.vk_layout, {.VERTEX}, 0, size_of(astro.GPU_Draw_Push_Constants), &push_constants)

        for surface in mesh.surfaces {
            vk.CmdDrawIndexed(cmd, surface.count, 1, surface.start_index, 0, 0)
        }
    }
}


ocean_mesh_deinit :: proc(self:^Ocean_Mesh) {
    delete(self.lod_transforms)
}
